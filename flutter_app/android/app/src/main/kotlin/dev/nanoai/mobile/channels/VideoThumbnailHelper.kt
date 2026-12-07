package dev.nanoai.mobile.channels

import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.os.Handler
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.ExecutorService
import java.util.concurrent.RejectedExecutionException

/**
 * Extrae y cachea un fotograma JPEG de videos locales fuera del hilo principal.
 *
 * QUÉ HACE: Decodifica un fotograma con `MediaMetadataRetriever` y lo guarda en caché.
 * CÓMO FUNCIONA: Ejecuta sobre el `ExecutorService` compartido del canal y libera
 *   `Bitmap` y `MediaMetadataRetriever` en `finally` para evitar fugas nativas.
 * POR QUÉ EXISTE: Aplica SRP para mantener `MediaCaptureChannelHandler.kt` < 200 líneas.
 */
internal object VideoThumbnailHelper {
    fun generate(
        cacheDir: File,
        file: File,
        executor: ExecutorService,
        mainHandler: Handler,
        isClosed: () -> Boolean,
        result: MethodChannel.Result,
    ) {
        if (isClosed() || !file.exists()) {
            result.success(null)
            return
        }
        val thumbDir = File(cacheDir, "nano_video_thumbs").apply { mkdirs() }
        val key = "${file.absolutePath.hashCode()}_${file.length()}.jpg"
        val outFile = File(thumbDir, key)
        if (outFile.exists() && outFile.length() > 0L) {
            result.success(outFile.absolutePath)
            return
        }
        try {
            executor.execute {
                if (isClosed()) return@execute
                val retriever = MediaMetadataRetriever()
                var frame: Bitmap? = null
                val savedPath = try {
                    retriever.setDataSource(file.absolutePath)
                    frame = retriever.getFrameAtTime(500_000L, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
                        ?: retriever.frameAtTime
                    if (frame != null) {
                        val ok = FileOutputStream(outFile).use { fos ->
                            frame.compress(Bitmap.CompressFormat.JPEG, 82, fos)
                        }
                        if (ok && outFile.length() > 0L) outFile.absolutePath
                        else { outFile.delete(); null }
                    } else null
                } catch (_: Throwable) {
                    outFile.delete()
                    null
                } finally {
                    frame?.recycle()
                    runCatching { retriever.release() }
                }
                mainHandler.post { if (!isClosed()) result.success(savedPath) }
            }
        } catch (_: RejectedExecutionException) {
            result.success(null)
        }
    }
}
