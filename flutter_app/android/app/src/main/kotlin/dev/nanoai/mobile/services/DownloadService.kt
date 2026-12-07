// DownloadService.kt — Servicio nativo de descargas de alto rendimiento en sandbox files/nano.
//
// QUÉ HACE:
// Descarga paquetes de bootstrap, rootfs y binarios auxiliares a `.part` con reemplazo atómico.
//
// CÓMO FUNCIONA:
// Usa buffers de E/S de 256 KiB (lectura y escritura) con bloques de 128 KiB, `Accept-Encoding:
// identity`, `Connection: keep-alive` y validación estricta de HTTP 2xx y cuota `maxBytes`.
//
// POR QUÉ EXISTE:
// Sustituye buffers lentos de 8 KiB por transferencia sostenida de alta velocidad (< 120 líneas).
package dev.nanoai.mobile

import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL

/** Servicio único para descargas controladas de alta velocidad hacia el sandbox files/nano. */
class DownloadService(private val pathPolicy: SecurePathPolicy) {
    companion object {
        const val DEFAULT_MAX_DOWNLOAD_BYTES: Long = 1024L * 1024L * 1024L // 1 GiB
        const val BOOTSTRAP_MAX_DOWNLOAD_BYTES: Long = 2L * 1024L * 1024L * 1024L // 2 GiB
        private const val STREAM_BUFFER_BYTES = 262_144 // 256 KiB
        private const val COPY_CHUNK_BYTES = 131_072 // 128 KiB
    }

    fun downloadToFile(
        urlStr: String,
        destFile: File,
        readTimeoutMs: Int = 300_000,
        maxBytes: Long = DEFAULT_MAX_DOWNLOAD_BYTES,
        onProgress: (Int, String) -> Unit,
    ) {
        require(maxBytes > 0) { "maxBytes must be positive" }
        pathPolicy.requireSafeDownloadUrl(urlStr)
        val safeDest = pathPolicy.requireInsideNanoFiles(destFile, "destPath")
        safeDest.parentFile?.mkdirs()
        val partFile = File(safeDest.parentFile, "${safeDest.name}.part")

        val conn = URL(urlStr).openConnection() as HttpURLConnection
        conn.connectTimeout = 15_000
        conn.readTimeout = readTimeoutMs
        conn.instanceFollowRedirects = true
        conn.setRequestProperty("Accept-Encoding", "identity")
        conn.setRequestProperty("Connection", "keep-alive")
        try {
            conn.connect()
            val status = conn.responseCode
            if (status !in 200..299) {
                throw IllegalStateException("Download failed with HTTP $status for $urlStr")
            }
            val total = conn.contentLengthLong
            if (total > maxBytes) {
                throw IllegalStateException("Download too large: $total bytes > limit $maxBytes bytes")
            }
            if (partFile.exists() && !partFile.delete()) {
                throw IllegalStateException("Cannot remove stale partial download: ${partFile.absolutePath}")
            }
            BufferedInputStream(conn.inputStream, STREAM_BUFFER_BYTES).use { input ->
                BufferedOutputStream(FileOutputStream(partFile), STREAM_BUFFER_BYTES).use { output ->
                    val buffer = ByteArray(COPY_CHUNK_BYTES)
                    var downloaded = 0L
                    var bytesRead: Int
                    var lastPct = -1
                    while (input.read(buffer).also { bytesRead = it } != -1) {
                        val nextDownloaded = downloaded + bytesRead
                        if (nextDownloaded > maxBytes) {
                            throw IllegalStateException(
                                "Download exceeded limit: $nextDownloaded bytes > $maxBytes bytes"
                            )
                        }
                        output.write(buffer, 0, bytesRead)
                        downloaded = nextDownloaded
                        if (total > 0) {
                            val pct = (downloaded * 100 / total).toInt()
                            if (pct != lastPct) {
                                lastPct = pct
                                onProgress(pct, "$downloaded/$total")
                            }
                        }
                    }
                    output.flush()
                }
            }
            if (safeDest.exists() && !safeDest.delete()) {
                throw IllegalStateException("Cannot replace existing file: ${safeDest.absolutePath}")
            }
            if (!partFile.renameTo(safeDest)) {
                partFile.copyTo(safeDest, overwrite = true)
                if (!partFile.delete()) {
                    android.util.Log.w("download", "partial file cleanup failed: ${partFile.absolutePath}")
                }
            }
            onProgress(100, "done")
        } catch (e: Exception) {
            if (partFile.exists() && !partFile.delete()) {
                android.util.Log.w("download", "partial file cleanup failed: ${partFile.absolutePath}")
            }
            throw e
        } finally {
            conn.disconnect()
        }
    }
}
