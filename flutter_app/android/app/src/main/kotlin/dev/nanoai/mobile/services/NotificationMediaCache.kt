package dev.nanoai.mobile.services

import android.app.Notification
import android.app.Notification.MessagingStyle
import android.content.ContentResolver
import android.graphics.Bitmap
import android.os.Bundle
import java.io.File
import java.io.FileOutputStream
import java.util.Locale

/**
 * QUÉ HACE: Gestiona el almacenamiento temporal y la purga automática de adjuntos
 * multimedia (imágenes, audios, videos y PDFs) extraídos de notificaciones entrantes.
 *
 * CÓMO FUNCIONA: Almacena archivos en `cacheDir/nano_notif_media/`, ejecuta una purga
 * FIFO/TTL (50 MB / 48 h) con throttle de 5 minutos y unifica el copiado desde URI en
 * [saveMessageAttachment] para eliminar código duplicado.
 *
 * POR QUÉ EXISTE: Previene saturación de almacenamiento interno en chats multimedia
 * de alto volumen manteniendo el componente cohesivo y `< 200` líneas.
 */
object NotificationMediaCache {
    private const val MEDIA_DIR_NAME = "nano_notif_media"
    private const val MAX_CACHE_BYTES = 50L * 1024L * 1024L
    private const val MAX_FILE_AGE_MS = 48L * 3600L * 1000L
    private const val PURGE_INTERVAL_MS = 5L * 60L * 1000L
    @Volatile private var lastPurgeTimeMs = 0L

    /** Devuelve (creándolo si no existe) el directorio temporal de adjuntos. */
    fun getMediaDir(cacheDir: File): File =
        File(cacheDir, MEDIA_DIR_NAME).apply { if (!exists()) mkdirs() }

    /** Purga archivos vencidos (> 48 h) o excedentes de cuota (> 50 MB) con throttle. */
    fun purgeMediaCache(cacheDir: File, force: Boolean = false) {
        val now = System.currentTimeMillis()
        if (!force && (now - lastPurgeTimeMs < PURGE_INTERVAL_MS)) return
        lastPurgeTimeMs = now
        try {
            val dir = File(cacheDir, MEDIA_DIR_NAME)
            if (!dir.exists() || !dir.isDirectory) return
            val files = dir.listFiles() ?: return
            var totalBytes = 0L

            for (file in files) {
                if (now - file.lastModified() > MAX_FILE_AGE_MS) file.delete()
                else totalBytes += file.length()
            }
            if (totalBytes > MAX_CACHE_BYTES) {
                val remaining = dir.listFiles()?.sortedBy { it.lastModified() } ?: return
                for (file in remaining) {
                    if (totalBytes <= MAX_CACHE_BYTES) break
                    val len = file.length()
                    if (file.delete()) totalBytes -= len
                }
            }
        } catch (_: Exception) {
            // Fallo de I/O en purga temporal no debe interrumpir el procesamiento.
        }
    }

    /** Extrae y guarda la imagen más reciente desde [messages] o `EXTRA_PICTURE`. */
    fun saveImage(
        cacheDir: File,
        contentResolver: ContentResolver,
        extras: Bundle?,
        messages: List<MessagingStyle.Message>?,
        postTime: Long,
    ): String? {
        if (extras == null) return null
        purgeMediaCache(cacheDir)
        return try {
            val imgMsg = messages?.lastOrNull {
                it.dataMimeType?.startsWith("image/") == true && it.dataUri != null
            }
            val dir = getMediaDir(cacheDir)
            if (imgMsg?.dataUri != null) {
                val ext = when (imgMsg.dataMimeType?.lowercase(Locale.ROOT)) {
                    "image/png" -> "png"
                    "image/webp" -> "webp"
                    else -> "jpg"
                }
                copyUriToCache(contentResolver, imgMsg.dataUri!!, File(dir, "img_$postTime.$ext"))
            } else {
                val bitmap = extras.get(Notification.EXTRA_PICTURE) as? Bitmap
                    ?: (extras.getParcelable("android.picture") as? Bitmap)
                    ?: return null
                val file = File(dir, "img_$postTime.jpg")
                if (file.exists() && file.length() > 0L) return file.absolutePath
                FileOutputStream(file).use { out -> bitmap.compress(Bitmap.CompressFormat.JPEG, 90, out) }
                file.absolutePath
            }
        } catch (_: Exception) {
            null
        }
    }

    /** Guarda el video adjunto más reciente de la notificación. */
    fun saveVideo(
        cacheDir: File,
        contentResolver: ContentResolver,
        messages: List<MessagingStyle.Message>?,
        postTime: Long,
    ): String? = saveMessageAttachment(
        cacheDir, contentResolver, messages, "vid_$postTime.mp4",
    ) { mime -> mime.startsWith("video/") }

    /** Guarda la nota de voz o audio adjunto más reciente de la notificación. */
    fun saveAudio(
        cacheDir: File,
        contentResolver: ContentResolver,
        messages: List<MessagingStyle.Message>?,
        postTime: Long,
    ): String? = saveMessageAttachment(
        cacheDir, contentResolver, messages, "voice_$postTime.opus",
    ) { mime -> mime.startsWith("audio/") }

    /** Guarda el documento PDF adjunto más reciente de la notificación. */
    fun savePdf(
        cacheDir: File,
        contentResolver: ContentResolver,
        messages: List<MessagingStyle.Message>?,
        postTime: Long,
    ): String? = saveMessageAttachment(
        cacheDir, contentResolver, messages, "document_$postTime.pdf",
    ) { mime -> mime.equals("application/pdf", ignoreCase = true) }

    private fun saveMessageAttachment(
        cacheDir: File,
        contentResolver: ContentResolver,
        messages: List<MessagingStyle.Message>?,
        fileName: String,
        mimeMatches: (String) -> Boolean,
    ): String? {
        if (messages.isNullOrEmpty()) return null
        purgeMediaCache(cacheDir)
        return try {
            val msg = messages.lastOrNull {
                val mime = it.dataMimeType ?: return@lastOrNull false
                mimeMatches(mime) && it.dataUri != null
            } ?: return null
            copyUriToCache(contentResolver, msg.dataUri!!, File(getMediaDir(cacheDir), fileName))
        } catch (_: Exception) {
            null
        }
    }

    private fun copyUriToCache(
        contentResolver: ContentResolver,
        uri: android.net.Uri,
        file: File,
    ): String? {
        if (file.exists() && file.length() > 0L) return file.absolutePath
        contentResolver.openInputStream(uri)?.use { input ->
            FileOutputStream(file).use { out -> input.copyTo(out) }
        } ?: return null
        return file.absolutePath
    }
}
