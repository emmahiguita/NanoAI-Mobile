package dev.nanoai.mobile.services

import android.app.Notification.MessagingStyle
import android.content.Context
import android.util.AtomicFile
import java.io.File
import java.security.MessageDigest
import java.util.Locale
import org.json.JSONArray
import org.json.JSONObject

/** Archiva solo la URI que Android asoció al mensaje, fuera de la caché temporal. */
internal class NotificationHistoryMedia(context: Context) {
    private val directory = File(context.filesDir, "nano/notification_history_media")
    private val resolver = context.contentResolver

    /** Copia por bloques con cupos estrictos; una copia incompleta nunca se publica. */
    fun capture(packageName: String, message: MessagingStyle.Message, atMs: Long): Attachment? {
        val uri = message.dataUri?.takeIf { it.scheme == "content" } ?: return null
        val mime = message.dataMimeType.orEmpty().lowercase(Locale.ROOT)
        val type = when {
            mime.startsWith("image/") -> "image"
            mime.startsWith("video/") -> "video"
            mime.startsWith("audio/") -> "voice"
            mime == "application/pdf" -> "document"
            else -> return null
        }
        val id = MessageDigest.getInstance("SHA-256")
            .digest("$packageName\u0000${message.timestamp}\u0000$uri".toByteArray(Charsets.UTF_8))
            .joinToString("") { "%02x".format(it) }
        val extension = mime.substringAfter('/').takeIf { EXTENSION.matches(it) } ?: "bin"
        val file = File(directory, "$id.$extension")
        // El evento multimedia queda registrado aunque no se pueda copiar el archivo.
        if (!store(file) { resolver.openInputStream(uri) }) return Attachment(id, "")
        val json = JSONObject().put("type", type).put("path", file.absolutePath)
            .put("mime", mime).put("at", atMs).put("source", packageName)
        return Attachment(id, JSONArray().put(json).toString())
    }

    /** Conserva los archivos archivados y rechaza capturas nuevas si no caben. */
    private fun store(file: File, open: () -> java.io.InputStream?): Boolean = synchronized(writeLock) {
        if (file.isFile && file.length() > 0L) return@synchronized true
        if (!directory.isDirectory && !directory.mkdirs()) return@synchronized false
        val archived = directory.listFiles() ?: return@synchronized false
        if (archived.size >= MAX_ARCHIVE_FILES) return@synchronized false
        val available = MAX_ARCHIVE_BYTES - archived.sumOf { it.length() }
        val limit = minOf(available, MAX_FILE_BYTES)
        if (limit <= 0L) return@synchronized false
        val atomic = AtomicFile(file)
        try {
            open()?.use { input ->
                val output = atomic.startWrite()
                try {
                    val buffer = ByteArray(32 * 1024)
                    var total = 0L
                    while (true) {
                        val size = input.read(buffer)
                        if (size < 0) break
                        total += size
                        check(total <= limit)
                        output.write(buffer, 0, size)
                    }
                    check(total > 0)
                    atomic.finishWrite(output)
                } catch (error: Exception) {
                    atomic.failWrite(output)
                    throw error
                }
            } ?: return@synchronized false
            file.isFile && file.length() > 0L
        } catch (_: Exception) {
            false
        }
    }

    data class Attachment(val id: String, val json: String)

    companion object {
        private val writeLock = Any()
        private val EXTENSION = Regex("[a-z0-9]{1,12}")
        private const val MAX_ARCHIVE_FILES = 1024
        private const val MAX_FILE_BYTES = 24L * 1024 * 1024
        private const val MAX_ARCHIVE_BYTES = 128L * 1024 * 1024
    }
}
