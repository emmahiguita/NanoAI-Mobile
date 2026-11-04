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
 * QUÉ HACE: Despacha una foto, video o documento a múltiples destinatarios de WhatsApp en cascada Fast-Chain.
 * CÓMO FUNCIONA: Pre-resuelve los vínculos nativos en ContactsContract.Data / ExactPhoneContactResolver.
 *                Para cada contacto abre WhatsApp directamente con ACTION_SEND + EXTRA_STREAM + jid,
 *                auto-envía sin salir de WhatsApp en pasos intermedios (returnToNano = false),
 *                y regresa automáticamente a Nano AI al terminar el último destinatario (returnToNano = true).
 * POR QUÉ: Permite enviar fotos o videos a dos personas, varias o todas de forma 100% determinista (< 190 líneas).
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

        val links = mutableListOf<Pair<String, WhatsAppContactLink>>()
        val preflight = unique.map { query ->
            when (val r = WhatsAppContactLinkResolver.resolve(context, query, pkg)) {
                is WhatsAppLinkResult.Found -> {
                    links += query to r.link
                    MediaOutcome(query, "resolved", r.link.jid)
                }
                is WhatsAppLinkResult.Ambiguous -> {
                    val phone = ExactPhoneContactResolver.resolve(context, query)
                    if (!phone.isNullOrBlank()) {
                        val link = WhatsAppContactLink(0L, 0L, "$phone@s.whatsapp.net", query)
                        links += query to link
                        MediaOutcome(query, "resolved", link.jid)
                    } else {
                        MediaOutcome(query, "ambiguous", "${r.count} cuentas encontradas.")
                    }
                }
                WhatsAppLinkResult.NotFound -> {
                    val digits = query.filter(Char::isDigit)
                    val phone = if (digits.length in 7..15) digits else ExactPhoneContactResolver.resolve(context, query)
                    if (!phone.isNullOrBlank()) {
                        val link = WhatsAppContactLink(0L, 0L, "$phone@s.whatsapp.net", query)
                        links += query to link
                        MediaOutcome(query, "resolved", link.jid)
                    } else {
                        MediaOutcome(query, "not_linked", "Sin número ni vínculo de WhatsApp.")
                    }
                }
            }
        }

        if (links.isEmpty()) {
            Log.w(TAG, "Ningún destinatario válido para multimedia: $preflight")
            onDone(false, preflight)
            return
        }

        val authority = "${context.packageName}.fileprovider"
        val fileUri: Uri = try {
            FileProvider.getUriForFile(context, authority, file)
        } catch (e: Exception) {
            Log.e(TAG, "Error obteniendo URI para archivo: ${e.message}")
            onDone(false, listOf(MediaOutcome("", "file_error", e.message.orEmpty())))
            return
        }
        val mimeType = resolveMimeType(file.name)

        listOf(pkg, "com.whatsapp", "com.whatsapp.w4b").forEach { p ->
            try { context.grantUriPermission(p, fileUri, Intent.FLAG_GRANT_READ_URI_PERMISSION) } catch (_: Exception) {}
        }

        val done = mutableListOf<MediaOutcome>()
        sendNext(links, 0, fileUri, mimeType, file.name, caption, pkg, done, onDone)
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
            onDone(true, done)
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
                if (!success) {
                    if (!isLast) AgentAccessibilityBridge.service?.let(WhatsAppReturnController::schedule)
                    return@post finishWithRemaining(links, index + 1, done, onDone)
                }
                if (isLast) {
                    awaitReturn(SystemClock.elapsedRealtime() + RETURN_WAIT_MS) {
                        onDone(true, done)
                    }
                } else {
                    main.postDelayed(
                        { sendNext(links, index + 1, fileUri, mimeType, fileName, caption, pkg, done, onDone) },
                        CHAIN_HOP_MS,
                    )
                }
            }
        }

        if (!armed) {
            done += MediaOutcome(requested, "not_armed", "No se pudo armar el auto-envío.")
            finishWithRemaining(links, index + 1, done, onDone)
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
            val launchContext = AgentAccessibilityBridge.service ?: context
            launchContext.startActivity(intent)
        } catch (e: Exception) {
            AgentAccessibilityBridge.disarmAutoSend("Fallo al iniciar WhatsApp: ${e.message}")
            done += MediaOutcome(requested, "launch_failed", e.message.orEmpty())
            finishWithRemaining(links, index + 1, done, onDone)
        }
    }

    private fun awaitReturn(deadline: Long, next: () -> Unit) {
        if (!WhatsAppReturnController.isReturning || SystemClock.elapsedRealtime() > deadline) {
            main.postDelayed(next, 120L)
        } else {
            main.postDelayed({ awaitReturn(deadline, next) }, POLL_MS)
        }
    }

    private fun finishWithRemaining(
        links: List<Pair<String, WhatsAppContactLink>>,
        from: Int,
        done: MutableList<MediaOutcome>,
        onDone: (Boolean, List<MediaOutcome>) -> Unit,
    ) {
        for (i in from until links.size) done += MediaOutcome(links[i].first, "skipped", "Detenido por fallo.")
        onDone(false, done)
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
