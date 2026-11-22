package dev.nanoai.mobile.services.whatsapp

import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import androidx.core.content.FileProvider
import dev.nanoai.mobile.services.AgentAccessibilityBridge
import java.io.File

/**
 * QUÉ HACE: Despacha una foto, video o documento a múltiples destinatarios en cascada Fast-Chain.
 * CÓMO FUNCIONA: Resuelve contactos en hilo secundario (evita ANR con 295+ contactos) y,
 *                si un contacto individual falla, continúa con los restantes sin abortar la difusión.
 */
internal class WhatsAppSequentialMediaSender(private val context: Context) {
    private val main = Handler(Looper.getMainLooper())

    data class MediaOutcome(val recipient: String, val status: String, val detail: String = "") {
        fun toMap() = mapOf("recipient" to recipient, "status" to status, "detail" to detail)
    }

    fun send(
        filePath: String,
        recipients: List<String>,
        caption: String,
        pkg: String,
        onDone: (ok: Boolean, outcomes: List<MediaOutcome>) -> Unit,
    ) {
        val unique = recipients.map(String::trim).filter(String::isNotEmpty).distinct()
        val file = File(filePath)
        if (!file.isFile || unique.isEmpty()) {
            onDone(false, listOf(MediaOutcome("", "invalid", "Archivo inexistente o sin destinatarios.")))
            return
        }
        Thread {
            val batch = WhatsAppBulkRecipientResolver.resolveAll(context, unique, pkg)
            val unresolved = batch.unresolved.map { MediaOutcome(it.recipient, it.status, it.detail) }
            main.post {
                if (batch.resolved.isEmpty()) {
                    Log.w(TAG, "Ningún destinatario válido para multimedia (${unresolved.size} sin resolver)")
                    onDone(false, unresolved)
                    return@post
                }
                startMediaDispatch(file, batch.resolved, unresolved, caption, pkg, onDone)
            }
        }.start()
    }

    private fun startMediaDispatch(
        file: File,
        links: List<Pair<String, WhatsAppContactLink>>,
        unresolved: List<MediaOutcome>,
        caption: String,
        pkg: String,
        onDone: (Boolean, List<MediaOutcome>) -> Unit,
    ) {
        val fileUri: Uri = try {
            FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
        } catch (e: Exception) {
            Log.e(TAG, "Error obteniendo URI para archivo: ${e.message}")
            onDone(false, listOf(MediaOutcome("", "file_error", e.message.orEmpty())))
            return
        }
        val mimeType = resolveMimeType(file.name)
        listOf(pkg, "com.whatsapp", "com.whatsapp.w4b").forEach { p ->
            try { context.grantUriPermission(p, fileUri, Intent.FLAG_GRANT_READ_URI_PERMISSION) } catch (_: Exception) {}
        }
        sendNext(links, 0, fileUri, mimeType, file.name, caption, pkg, unresolved.toMutableList(), onDone)
    }

    private fun sendNext(
        links: List<Pair<String, WhatsAppContactLink>>,
        index: Int,
        fileUri: Uri,
        mimeType: String,
        fileName: String,
        caption: String,
        pkg: String,
        done: MutableList<MediaOutcome>,
        onDone: (Boolean, List<MediaOutcome>) -> Unit,
    ) {
        if (index >= links.size) {
            onDone(done.any { it.status == "sent" }, done)
            return
        }
        val (requested, link) = links[index]
        val isLast = index == links.lastIndex
        val name = link.displayName.ifBlank { link.phoneDigits }
        val alias = listOf(name, "$name (Tú)", "$name (You)").joinToString(",")
        Log.i(TAG, "Fast-Chain Media ${index + 1}/${links.size} a $name (${link.jid}) [returnToNano=$isLast]")

        val armed = AgentAccessibilityBridge.armAutoSendAndReturn(
            targetPkg = pkg,
            targetContact = link.phoneDigits,
            expectedAlias = alias,
            timeoutMs = 25_000L,
            documentName = if (mimeType == "application/pdf") fileName else null,
            returnToNano = isLast,
        ) { success, message ->
            main.post {
                done += MediaOutcome(requested, if (success) "sent" else "failed", message)
                if (isLast) {
                    if (!success) AgentAccessibilityBridge.service?.let(WhatsAppReturnController::schedule)
                    awaitReturn(SystemClock.elapsedRealtime() + RETURN_WAIT_MS) {
                        onDone(done.any { it.status == "sent" }, done)
                    }
                } else {
                    val hopDelay = WhatsAppCadenceController.nextMediaHopMs(index + 1)
                    main.postDelayed(
                        { sendNext(links, index + 1, fileUri, mimeType, fileName, caption, pkg, done, onDone) },
                        hopDelay,
                    )
                }
            }
        }
        if (!armed) {
            done += MediaOutcome(requested, "not_armed", "No se pudo armar el auto-envío.")
            advanceAfterFailure(links, index, fileUri, mimeType, fileName, caption, pkg, done, onDone)
            return
        }
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = mimeType
            putExtra(Intent.EXTRA_STREAM, fileUri)
            if (caption.isNotBlank()) putExtra(Intent.EXTRA_TEXT, caption)
            clipData = ClipData.newUri(context.contentResolver, "Nano media", fileUri)
            putExtra("jid", link.jid)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            setPackage(pkg)
        }
        try {
            (AgentAccessibilityBridge.service ?: context).startActivity(intent)
        } catch (e: Exception) {
            AgentAccessibilityBridge.disarmAutoSend("Fallo al iniciar WhatsApp: ${e.message}")
            done += MediaOutcome(requested, "launch_failed", e.message.orEmpty())
            advanceAfterFailure(links, index, fileUri, mimeType, fileName, caption, pkg, done, onDone)
        }
    }

    private fun advanceAfterFailure(
        links: List<Pair<String, WhatsAppContactLink>>,
        index: Int,
        fileUri: Uri,
        mimeType: String,
        fileName: String,
        caption: String,
        pkg: String,
        done: MutableList<MediaOutcome>,
        onDone: (Boolean, List<MediaOutcome>) -> Unit,
    ) {
        if (index >= links.lastIndex) {
            onDone(done.any { it.status == "sent" }, done)
        } else {
            val hopDelay = WhatsAppCadenceController.nextMediaHopMs(index + 1)
            main.postDelayed(
                { sendNext(links, index + 1, fileUri, mimeType, fileName, caption, pkg, done, onDone) },
                hopDelay,
            )
        }
    }

    private fun awaitReturn(deadline: Long, next: () -> Unit) {
        if (!WhatsAppReturnController.isReturning || SystemClock.elapsedRealtime() > deadline) {
            main.postDelayed(next, 120L)
        } else {
            main.postDelayed({ awaitReturn(deadline, next) }, POLL_MS)
        }
    }

    private fun resolveMimeType(name: String): String = when (name.substringAfterLast('.', "").lowercase()) {
        "jpg", "jpeg" -> "image/jpeg"
        "png" -> "image/png"
        "webp" -> "image/webp"
        "mp4" -> "video/mp4"
        "pdf" -> "application/pdf"
        "csv" -> "text/comma-separated-values"
        "txt" -> "text/plain"
        else -> "*/*"
    }

    private companion object {
        private const val TAG = "nanoagent_seq_media"
        private const val CHAIN_HOP_MS = 650L
        private const val RETURN_WAIT_MS = 2_500L
        private const val POLL_MS = 100L
    }
}
