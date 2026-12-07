package dev.nanoai.mobile.services

import android.graphics.Bitmap
import java.io.ByteArrayOutputStream
import java.util.concurrent.Callable
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.Future
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.TimeUnit
import java.util.concurrent.TimeoutException
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

/**
 * QUÉ HACE: Comprime capturas [Bitmap] a PNG fuera del binder thread de accesibilidad
 * con timeout acotado de 1500 ms, escalado eficiente y reciclaje único del bitmap.
 *
 * CÓMO FUNCIONA: Administra un pool daemon de 4 hilos reiniciable ([start]/[shutdown]),
 * escala capturas grandes a un máximo de 720 px de ancho para evitar presión IPC y ejecuta
 * la compresión en un [Future] acotado por [PNG_TIMEOUT_MS].
 *
 * POR QUÉ EXISTE: Evita bloqueos del hilo binder (ANR), timeouts falsos (`-3` en 1080x2400)
 * y fugas de memoria nativa de [Bitmap], manteniendo [NanoAtomicSnapshotter] `< 200` líneas.
 */
internal object NanoAtomicPngEncoder {
    const val ERROR_PNG_ENCODING = -2
    const val ERROR_PNG_TIMEOUT = -3
    private const val PNG_TIMEOUT_MS = 1500L
    private const val MAX_WIDTH_PX = 720

    private val executorLock = Any()
    private val workerCounter = AtomicInteger(0)
    @Volatile private var acceptingCaptures = false
    @Volatile private var pngExecutor: ExecutorService? = null

    /** Habilita y crea bajo demanda el pool daemon de compresión PNG. */
    fun start() {
        synchronized(executorLock) {
            acceptingCaptures = true
            if (pngExecutor == null || pngExecutor?.isShutdown == true) {
                pngExecutor = newExecutor()
            }
        }
    }

    /** Detiene el pool daemon al destruirse `AgentAccessibilityService`. */
    fun shutdown() {
        val executor = synchronized(executorLock) {
            acceptingCaptures = false
            val current = pngExecutor
            pngExecutor = null
            current
        }
        executor?.shutdownNow()
    }

    /** Comprime [bitmap] con timeout y recicla exactamente una vez pase lo que pase. */
    fun encodeAsync(
        bitmap: Bitmap,
        onComplete: (bytes: ByteArray?, errorCode: Int?) -> Unit,
    ) {
        val executor = synchronized(executorLock) {
            if (!acceptingCaptures) null
            else pngExecutor ?: newExecutor().also { pngExecutor = it }
        }
        if (executor == null) {
            bitmap.recycle()
            onComplete(null, ERROR_PNG_ENCODING)
            return
        }

        val compressionStarted = AtomicBoolean(false)
        val bitmapRecycled = AtomicBoolean(false)
        fun recycleOnce() {
            if (bitmapRecycled.compareAndSet(false, true)) bitmap.recycle()
        }

        var compressionFuture: Future<ByteArray>? = null
        try {
            val future = executor.submit(Callable {
                compressionStarted.set(true)
                var scaled: Bitmap? = null
                try {
                    val target = if (bitmap.width > MAX_WIDTH_PX && bitmap.height > 0) {
                        val newH = (bitmap.height.toLong() * MAX_WIDTH_PX / bitmap.width).toInt().coerceAtLeast(1)
                        Bitmap.createScaledBitmap(bitmap, MAX_WIDTH_PX, newH, true).also {
                            if (it !== bitmap) scaled = it
                        }
                    } else {
                        bitmap
                    }
                    val output = ByteArrayOutputStream()
                    target.compress(Bitmap.CompressFormat.PNG, 100, output)
                    output.toByteArray()
                } finally {
                    scaled?.recycle()
                    recycleOnce()
                }
            })
            compressionFuture = future
            executor.execute {
                try {
                    onComplete(future.get(PNG_TIMEOUT_MS, TimeUnit.MILLISECONDS), null)
                } catch (_: TimeoutException) {
                    if (future.cancel(true) && !compressionStarted.get()) recycleOnce()
                    onComplete(null, ERROR_PNG_TIMEOUT)
                } catch (_: Throwable) {
                    onComplete(null, ERROR_PNG_ENCODING)
                }
            }
        } catch (_: RejectedExecutionException) {
            val future = compressionFuture
            if (future == null || (future.cancel(true) && !compressionStarted.get())) {
                recycleOnce()
            }
            onComplete(null, ERROR_PNG_ENCODING)
        }
    }

    private fun newExecutor(): ExecutorService =
        Executors.newFixedThreadPool(4) { runnable ->
            Thread(
                runnable,
                "nano-atomic-png-${workerCounter.incrementAndGet()}",
            ).apply { isDaemon = true }
        }
}
