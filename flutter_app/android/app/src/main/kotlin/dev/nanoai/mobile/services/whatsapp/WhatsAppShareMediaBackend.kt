package dev.nanoai.mobile.services.whatsapp

import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.Log
import androidx.core.content.FileProvider
import dev.nanoai.mobile.services.AgentAccessibilityBridge
import java.io.File

/**
 * QUÉ HACE: Backend principal de orquestación para compartir fotos, vídeos, PDFs y audios en WhatsApp.
 * CÓMO FUNCIONA: Resuelve destinatario (JID nativo, agenda o selector), prepara FileProvider y arma autoenvío.
 * POR QUÉ: Envía imágenes, vídeos y PDFs desde chat abierto y negocio sin fallos (< 180 líneas).
 */
class WhatsAppShareMediaBackend(private val context: Context) {

    companion object {
        private const val TAG = "nanoagent_share"
    }

    fun shareMedia(
        filePath: String,
        targetContact: String?,
        targetAlias: String? = null,
        recipientKind: String = "direct",
        recipientVerified: Boolean = false,
        caption: String = "",
        requestedPackage: String = "com.whatsapp",
        autoSend: Boolean = false
    ): Boolean {
        if (AgentAccessibilityBridge.isAutoSendArmed || WhatsAppReturnController.isReturning) return false
        val resolved = try { File(filePath).canonicalFile } catch (_: Exception) { File(filePath) }
        val file = if (resolved.isFile) resolved else File(filePath)
        if (!file.isFile) {
            Log.e(TAG, "Fail-closed: Archivo inválido: $filePath")
            return false
        }

        try {
            val authority = "${context.packageName}.fileprovider"
            val fileUri: Uri = FileProvider.getUriForFile(context, authority, file)
            val mimeType = resolveMimeType(file.name)

            val isMultiTarget = targetContact?.contains(",") == true || targetAlias?.contains(",") == true
            val queryTarget = targetAlias?.takeIf { it.isNotBlank() } ?: targetContact.orEmpty()

            // Conserva el destino expl?cito del chat; la agenda solo resuelve nombres.
            val explicitJid = targetContact?.trim()?.let { directJid(it, recipientKind) }
            val needsLookup = explicitJid == null && !isMultiTarget &&
                recipientKind != "group" && queryTarget.isNotBlank()
            val resolvedLink = if (needsLookup) {
                (WhatsAppContactLinkResolver.resolve(context, queryTarget, requestedPackage) as? WhatsAppLinkResult.Found)?.link
            } else null
            val resolvedPhone = if (needsLookup && resolvedLink == null) {
                ExactPhoneContactResolver.resolve(context, queryTarget)
            } else null

            val effectiveContact = resolvedLink?.phoneDigits ?: resolvedPhone ?: targetContact
            val effectiveAlias = resolvedLink?.displayName ?: targetAlias ?: queryTarget
            val trustedJid = explicitJid ?: resolvedLink?.jid
                ?: resolvedPhone?.let { directJid(it, recipientKind) }

            val intent = Intent(Intent.ACTION_SEND).apply {
                type = mimeType
                putExtra(Intent.EXTRA_STREAM, fileUri)
                if (caption.isNotBlank()) putExtra(Intent.EXTRA_TEXT, caption)
                clipData = ClipData.newUri(context.contentResolver, "Nano media", fileUri)
                if (trustedJid != null) putExtra("jid", trustedJid)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }

            // Si el paquete solicitado no está instalado, cae automáticamente al otro WhatsApp disponible.
            val alternatePackage = if (requestedPackage == "com.whatsapp.w4b") "com.whatsapp" else "com.whatsapp.w4b"
            val targetPackage = listOf(requestedPackage, alternatePackage).firstOrNull { pkg ->
                Intent(intent).setPackage(pkg).resolveActivity(context.packageManager) != null
            } ?: return false
            context.grantUriPermission(targetPackage, fileUri, Intent.FLAG_GRANT_READ_URI_PERMISSION)

            val autoSendArmed = if (
                !dev.nanoai.mobile.BuildConfig.PLAY_STORE_BUILD &&
                autoSend &&
                AgentAccessibilityBridge.service != null &&
                (!effectiveAlias.isNullOrBlank() || !effectiveContact.isNullOrBlank())
            ) {
                armAccessibilityMediaSend(
                    effectiveContact,
                    effectiveAlias.ifBlank { effectiveContact.orEmpty() },
                    recipientKind,
                    targetPackage,
                    if (mimeType == "application/pdf") file.name else null
                )
            } else false

            Log.i(TAG, "shareMedia: autoSend=$autoSend, serviceReady=${AgentAccessibilityBridge.service != null}, contact=$effectiveContact, alias=$effectiveAlias, jid=$trustedJid, autoSendArmed=$autoSendArmed")

            return WhatsAppShareLauncher(context).launch(intent, targetPackage)
        } catch (e: Exception) {
            Log.e(TAG, "Error fatal en preparación multimedia: ${e.message}", e)
            AgentAccessibilityBridge.disarmAutoSend()
            return false
        }
    }

    private fun armAccessibilityMediaSend(
        targetContact: String?,
        targetAlias: String,
        recipientKind: String,
        pkg: String,
        documentName: String?,
    ): Boolean {
        val digits = if (recipientKind == "group") null else targetContact
            ?.let { directJid(it.trim(), recipientKind) }
            ?.takeIf { it.endsWith("@s.whatsapp.net", ignoreCase = true) }
            ?.substringBefore('@')
        return AgentAccessibilityBridge.armAutoSendAndReturn(
            targetPkg = pkg,
            targetContact = digits,
            expectedAlias = targetAlias,
            timeoutMs = 25_000L,
            documentName = documentName,
        )
    }

    /** Acepta direcciones t?cnicas completas y nunca extrae d?gitos de un alias o LID. */
    private fun directJid(raw: String, kind: String): String? {
        if (kind == "group") {
            return raw.takeIf { Regex("^[0-9-]+@g[.]us$", RegexOption.IGNORE_CASE).matches(it) }
        }
        if (Regex("^[0-9]+@(s[.]whatsapp[.]net|lid)$", RegexOption.IGNORE_CASE).matches(raw)) {
            return raw
        }
        if (!Regex("^[+0-9 ().-]+$").matches(raw)) return null
        return raw.filter(Char::isDigit).takeIf { it.length in 7..15 }?.let { "$it@s.whatsapp.net" }
    }

    private fun resolveMimeType(fileName: String): String {
        return when (fileName.substringAfterLast('.', "").lowercase()) {
            "jpg", "jpeg" -> "image/jpeg"
            "png" -> "image/png"
            "webp" -> "image/webp"
            "gif" -> "image/gif"
            "heic", "heif" -> "image/heic"
            "mp4", "m4v" -> "video/mp4"
            "mov" -> "video/quicktime"
            "3gp" -> "video/3gpp"
            "mkv" -> "video/x-matroska"
            "pdf" -> "application/pdf"
            "ogg" -> "audio/ogg"
            "mp3" -> "audio/mpeg"
            else -> "*/*"
        }
    }
}
