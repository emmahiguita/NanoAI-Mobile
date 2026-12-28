package dev.nanoai.mobile.services

import android.content.ContentValues
import android.content.Context
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import java.io.File
import java.io.FileOutputStream
import java.io.OutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/**
 * Descargador de música y vídeo por bloques `Range` de 1 MiB con guardado directo en `MediaStore`.
 *
 * - QUÉ HACE: Descarga flujos directos de audio (`M4A`/`MP3`/`WebM`) y vídeo (`MP4`) sin errores
 *   `403` en `googlevideo.com` y los indexa en `Music/NanoAI` (audio) o `Download/NanoAI/Videos`.
 * - CÓMO FUNCIONA: Solicita bloques acotados `Range: bytes=start-end` con `Accept-Encoding: identity`
 *   (omitiendo `Origin`/`Referer` en `googlevideo.com` para flujos `VISIONOS`), escribe mediante
 *   `MediaStore` con `IS_PENDING = 1 -> 0` (cero permisos extra en Android 10–15).
 * - POR QUÉ EXISTE: Reemplaza `DownloadManager` en flujos adaptativos de YouTube que devolvían
 *   `403` o archivos corruptos al no usar `Range` chunking (< 180 líneas).
 */
internal class NanoMusicRangeDownloader(private val ctx: Context) {

    private val worker = Executors.newFixedThreadPool(2) { r ->
        Thread(r, "nano-music-dl").apply { isDaemon = true }
    }
    private val mainHandler = Handler(Looper.getMainLooper())

    fun download(
        url: String,
        suggestedName: String,
        mimeType: String,
        isAudio: Boolean,
        referer: String? = null,
        onDone: (Boolean, String?, String?, Long, String?) -> Unit,
    ) {
        val uri = runCatching { Uri.parse(url) }.getOrNull()
        if (uri == null || uri.scheme !in setOf("http", "https") || uri.host.isNullOrEmpty()) {
            mainHandler.post { onDone(false, null, null, 0L, "URL inválida") }
            return
        }
        worker.execute {
            val res = runCatching { executeDownload(url, suggestedName, mimeType, isAudio, referer) }
            mainHandler.post {
                res.onSuccess { r -> onDone(r.ok, r.displayPath, r.contentUri, r.bytes, r.error) }
                    .onFailure { onDone(false, null, null, 0L, it.message ?: "Error de descarga") }
            }
        }
    }

    private data class DlResult(
        val ok: Boolean, val displayPath: String?, val contentUri: String?, val bytes: Long, val error: String?,
    )

    private fun executeDownload(
        url: String,
        suggestedName: String,
        mimeType: String,
        isAudio: Boolean,
        referer: String? = null,
    ): DlResult {
        val cleanMime = mimeType.substringBefore(';').trim().ifEmpty {
            if (isAudio) "audio/mp4" else "video/mp4"
        }
        val safeName = sanitizeFilename(suggestedName, cleanMime, isAudio)
        val isGoogleVideo = url.contains("googlevideo.com", ignoreCase = true)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val collection = if (isAudio) {
                MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            } else {
                MediaStore.Downloads.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            }
            val relPath = if (isAudio) "${Environment.DIRECTORY_MUSIC}/NanoAI" else "${Environment.DIRECTORY_DOWNLOADS}/NanoAI/Videos"
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, safeName)
                put(MediaStore.MediaColumns.MIME_TYPE, cleanMime)
                put(MediaStore.MediaColumns.RELATIVE_PATH, relPath)
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val resolver = ctx.contentResolver
            val itemUri = resolver.insert(collection, values)
                ?: return DlResult(false, null, null, 0L, "No se pudo crear archivo en MediaStore")
            val written = try {
                resolver.openOutputStream(itemUri)?.use { out ->
                    streamChunks(url, out, isGoogleVideo, referer)
                } ?: -1L
            } catch (_: Exception) {
                -1L
            }
            if (written > 0L) {
                val done = ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }
                resolver.update(itemUri, done, null, null)
                return DlResult(true, "$relPath/$safeName", itemUri.toString(), written, null)
            }
            runCatching { resolver.delete(itemUri, null, null) }
            return DlResult(false, null, null, 0L, "No se pudo descargar el flujo de audio/vídeo")
        }

        val baseDir = Environment.getExternalStoragePublicDirectory(
            if (isAudio) Environment.DIRECTORY_MUSIC else Environment.DIRECTORY_DOWNLOADS,
        )
        val dir = File(baseDir, "NanoAI").apply { mkdirs() }
        val file = File(dir, safeName)
        val written = runCatching { FileOutputStream(file).use { streamChunks(url, it, isGoogleVideo, referer) } }.getOrDefault(-1L)
        if (written > 0L && file.length() > 0) {
            runCatching { MediaScannerConnection.scanFile(ctx, arrayOf(file.path), arrayOf(cleanMime), null) }
            return DlResult(true, file.path, file.path, written, null)
        }
        runCatching { file.delete() }
        return DlResult(false, null, null, 0L, "Descarga fallida")
    }

    /** Descarga en bloques HTTP Range de 1 MiB (evita 403 en `googlevideo.com` y sitios con Referer). */
    private fun streamChunks(url: String, out: OutputStream, isGoogleVideo: Boolean, referer: String?): Long {
        val chunkSize = 1_048_576L
        var offset = 0L
        var totalLength = -1L
        val buf = ByteArray(32_768)

        while (totalLength < 0L || offset < totalLength) {
            val end = if (totalLength > 0L) minOf(offset + chunkSize - 1L, totalLength - 1L) else offset + chunkSize - 1L
            val conn = (URL(url).openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = true
                connectTimeout = 10_000
                readTimeout = 15_000
                setRequestProperty("Accept-Encoding", "identity")
                setRequestProperty("Range", "bytes=$offset-$end")
                if (!isGoogleVideo) {
                    setRequestProperty("User-Agent", "Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36")
                    referer?.trim()?.takeIf { it.startsWith("http") }?.let { setRequestProperty("Referer", it) }
                }
            }
            try {
                val code = conn.responseCode
                if (code != HttpURLConnection.HTTP_PARTIAL && code != HttpURLConnection.HTTP_OK) return -1L
                if (totalLength < 0L) {
                    totalLength = parseTotalLength(conn.getHeaderField("Content-Range"), conn.contentLengthLong)
                }
                var chunkRead = 0L
                conn.inputStream.use { input ->
                    while (true) {
                        val n = input.read(buf)
                        if (n <= 0) break
                        out.write(buf, 0, n)
                        chunkRead += n
                    }
                }
                if (chunkRead <= 0L) break
                offset += chunkRead
                if (code == HttpURLConnection.HTTP_OK || (totalLength < 0L && chunkRead < chunkSize)) break
            } finally {
                conn.disconnect()
            }
        }
        out.flush()
        return if (offset > 0L && (totalLength < 0L || offset >= totalLength)) offset else -1L
    }

    private fun parseTotalLength(contentRange: String?, contentLength: Long): Long {
        if (!contentRange.isNullOrEmpty()) {
            val slash = contentRange.lastIndexOf('/')
            if (slash >= 0) {
                contentRange.substring(slash + 1).trim().toLongOrNull()?.takeIf { it > 0 }?.let { return it }
            }
        }
        return if (contentLength > 0) contentLength else -1L
    }

    private fun sanitizeFilename(raw: String, mime: String, isAudio: Boolean): String {
        val clean = raw.replace(Regex("""[^\p{L}\p{N}._\- ]+"""), "").trim('.', ' ')
        val ext = clean.substringAfterLast('.', "").lowercase()
        val valid = setOf("m4a", "mp3", "webm", "ogg", "opus", "wav", "aac", "flac", "mp4")
        val targetExt = if (ext in valid) ext else when {
            mime.contains("mpeg") -> "mp3"
            mime.contains("webm") -> "webm"
            isAudio -> "m4a"
            else -> "mp4"
        }
        val stem = clean.substringBeforeLast('.', clean).take(56).ifBlank { if (isAudio) "nano_musica" else "nano_video" }
        return "$stem.$targetExt"
    }

    fun destroy() {
        worker.shutdownNow()
    }
}
