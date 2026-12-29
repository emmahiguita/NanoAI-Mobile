package dev.nanoai.mobile.services

import android.app.DownloadManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import java.io.File
import java.util.UUID

/** Guarda archivos en Descargas y confirma el resultado con DownloadManager. */
internal class NanoMediaDownloader(private val ctx: Context) {
    private data class Pending(
        val path: String,
        val category: String,
        val token: String?,
        val done: (Boolean, String?) -> Unit,
    )

    private val dm = ctx.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
    private val pending = mutableMapOf<Long, Pending>()

    /** La notificación solo despierta la consulta del ID que pertenece a Nano. */
    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action != DownloadManager.ACTION_DOWNLOAD_COMPLETE) return
            val id = intent.getLongExtra(DownloadManager.EXTRA_DOWNLOAD_ID, -1L)
            val request = pending[id] ?: return
            val state = runCatching {
                dm.query(DownloadManager.Query().setFilterById(id))?.use { cursor ->
                    if (!cursor.moveToFirst()) return@use null
                    val status = cursor.getInt(cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS))
                    val bytes = cursor.getLong(cursor.getColumnIndexOrThrow(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR))
                    status to bytes
                }
            }.getOrNull() ?: return
            if (state.first != DownloadManager.STATUS_SUCCESSFUL &&
                state.first != DownloadManager.STATUS_FAILED) return

            pending.remove(id)
            val saved = state.first == DownloadManager.STATUS_SUCCESSFUL &&
                state.second > 0 && runCatching {
                    dm.getUriForDownloadedFile(id) != null &&
                        acceptsMime(request.category, dm.getMimeTypeForDownloadedFile(id))
                }.getOrDefault(false)
            if (saved) {
                runCatching { MediaScannerConnection.scanFile(ctx, arrayOf(request.path), null, null) }
            } else {
                runCatching { dm.remove(id) }
            }
            request.done(saved, request.path.takeIf { saved })
        }
    }

    init {
        val filter = IntentFilter(DownloadManager.ACTION_DOWNLOAD_COMPLETE)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ctx.registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            ctx.registerReceiver(receiver, filter)
        }
    }

    /** Usa almacenamiento público administrado y cabeceras CDN de origen por plataforma. */
    fun download(
        url: String,
        suggestedName: String? = null,
        requestedCategory: String? = null,
        token: String? = null,
        onDone: (Boolean, String?) -> Unit,
    ) {
        val uri = Uri.parse(url)
        if (uri.scheme !in setOf("http", "https") || uri.host.isNullOrEmpty() || uri.userInfo != null) {
            onDone(false, null)
            return
        }
        val category = requestedCategory ?: categoryFor(uri)
        val folder = when (category) {
            "image" -> "Imagenes"
            "audio" -> "Audios"
            "document" -> "Documentos"
            else -> "Videos"
        }
        val name = fileName(uri, suggestedName, category)
        val relative = "NanoAI/$folder/$name"
        val path = File(
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
            relative,
        ).path
        val id = runCatching {
            val request = DownloadManager.Request(uri).apply {
                setTitle(name)
                setDescription("Descargando con Búho AI…")
                setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
                setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, relative)
                setAllowedOverMetered(true)
                setAllowedOverRoaming(false)
                addRequestHeader("User-Agent", MOBILE_UA)
                refererForHost(uri.host.orEmpty())?.let { addRequestHeader("Referer", it) }
            }
            dm.enqueue(request)
        }.getOrElse {
            onDone(false, null)
            return
        }
        pending[id] = Pending(path, category, token, onDone)
    }

    /** Cancela solo el ID vinculado al turno que inició la descarga. */
    fun cancel(token: String?): Boolean {
        if (token.isNullOrEmpty()) return false
        val id = pending.entries.firstOrNull { it.value.token == token }?.key ?: return false
        val cancelled = runCatching { dm.remove(id) > 0 }.getOrDefault(false)
        if (cancelled) pending.remove(id)?.done?.invoke(false, null)
        return cancelled
    }

    /** Cierra las operaciones del canal al desmontar el motor Flutter. */
    fun detach() {
        val ids = pending.keys.toLongArray()
        pending.clear()
        if (ids.isNotEmpty()) runCatching { dm.remove(*ids) }
        runCatching { ctx.unregisterReceiver(receiver) }
    }

    /** Rechaza páginas HTML de error o listas M3U8, aceptando contenedores válidos. */
    private fun acceptsMime(category: String, header: String?): Boolean {
        val mime = header.orEmpty().substringBefore(';').trim().lowercase()
        if (mime in setOf("", "application/octet-stream", "binary/octet-stream")) return true
        return when (category) {
            "image" -> mime.startsWith("image/")
            "audio" -> (mime.startsWith("audio/") || mime == "video/mp4" || mime == "video/webm") &&
                !mime.contains("mpegurl")
            "document" -> mime == "application/pdf" || mime == "application/msword" ||
                mime == "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
            else -> mime.startsWith("video/") && mime != "video/mp2t"
        }
    }

    /** El título del archivo nunca se interpreta como un segmento de ruta. */
    private fun fileName(uri: Uri, suggested: String?, category: String): String {
        val clean = (suggested ?: uri.lastPathSegment.orEmpty())
            .replace(Regex("[^\\p{L}\\p{N}._ -]"), "_").trim('.', ' ')
        val extension = clean.substringAfterLast('.', "").lowercase()
        val suffix = if (extension in mediaExtensions) extension else when (category) {
            "image" -> "jpg"
            "audio" -> "m4a"
            "document" -> "pdf"
            else -> "mp4"
        }
        val stem = clean.substringBeforeLast('.', clean).take(64).ifBlank { "nano" }
        return "${stem}_${UUID.randomUUID().toString().take(8)}.$suffix"
    }

    companion object {
        private const val MOBILE_UA =
            "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36"
        private val audioExtensions = setOf("mp3", "m4a", "wav", "ogg", "aac", "flac")
        private val imageExtensions = setOf("jpg", "jpeg", "png", "gif", "webp", "avif")
        private val documentExtensions = setOf("pdf", "doc", "docx")
        private val mediaExtensions = audioExtensions + imageExtensions + documentExtensions +
            setOf("mp4", "webm", "mov", "m4v", "mkv", "avi", "mpeg", "3gp")

        fun isMediaUrl(url: String): Boolean = extensionOf(Uri.parse(url)) in mediaExtensions

        private fun extensionOf(uri: Uri): String =
            uri.lastPathSegment.orEmpty().substringAfterLast('.', "").lowercase()

        private fun categoryFor(uri: Uri): String = when (extensionOf(uri)) {
            in audioExtensions -> "audio"
            in imageExtensions -> "image"
            in documentExtensions -> "document"
            else -> "video"
        }

        private fun refererForHost(host: String): String? {
            val h = host.lowercase()
            fun matches(vararg domains: String) = domains.any { h == it || h.endsWith(".$it") }
            return when {
                matches("twimg.com", "x.com", "twitter.com") -> "https://x.com/"
                matches("googlevideo.com", "youtube.com", "youtu.be") -> "https://www.youtube.com/"
                matches("soundcloud.com", "sndcdn.com") -> "https://soundcloud.com/"
                matches("tiktok.com", "tiktokcdn.com", "tiktokv.com") -> "https://www.tiktok.com/"
                matches("cdninstagram.com", "instagram.com") -> "https://www.instagram.com/"
                matches("fbcdn.net", "facebook.com") -> "https://www.facebook.com/"
                matches("redd.it", "reddit.com", "redditmedia.com") -> "https://www.reddit.com/"
                matches("pinimg.com", "pinterest.com") -> "https://www.pinterest.com/"
                matches("vimeo.com", "vimeocdn.com") -> "https://vimeo.com/"
                else -> null
            }
        }
    }
}
