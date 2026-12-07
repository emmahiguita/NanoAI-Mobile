package dev.nanoai.mobile.channels

import android.content.Context
import android.graphics.Bitmap
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Build
import android.os.Handler
import android.os.Looper
import dev.nanoai.mobile.services.AgentAccessibilityBridge
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

/**
 * Captura visual JPEG liviana y detección de transporte de red para visión en vivo.
 *
 * QUÉ HACE: captura la pantalla vía `AgentAccessibilityBridge`, la escala y comprime
 * a JPEG en un hilo dedicado, y reporta si el dispositivo usa Wi-Fi o datos móviles.
 * CÓMO FUNCIONA: recicla ambos `Bitmap` (original y escalado) en `finally` y devuelve
 * los bytes JPEG en el hilo principal a Flutter.
 * POR QUÉ EXISTE: separa visión en tiempo real de los controles de hardware/media (SRP).
 */
internal class NanoScreenVisionCapture(context: Context) {

    private val appContext = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private val frameExecutor = Executors.newSingleThreadExecutor()

    fun close() {
        frameExecutor.shutdownNow()
    }

    /** Devuelve el transporte de red activo ("wifi", "cellular", "other", "none"). */
    fun getNetworkTransport(): String {
        val cm = appContext.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return "unknown"
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return "other"
        val caps = cm.getNetworkCapabilities(cm.activeNetwork) ?: return "none"
        return when {
            caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) ||
                caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "wifi"
            caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "cellular"
            else -> "other"
        }
    }

    /** Captura la pantalla actual como JPEG liviano (~20-45 KB) para Gemini Live. */
    fun captureScreenJpeg(maxWidth: Int, quality: Int, result: MethodChannel.Result) {
        val service = AgentAccessibilityBridge.service
        if (service == null) {
            result.success(null)
            return
        }
        mainHandler.post {
            service.takeScreenshotDetailed { bitmap, _ ->
                if (bitmap == null) {
                    result.success(null)
                    return@takeScreenshotDetailed
                }
                frameExecutor.execute {
                    var scaled: Bitmap? = null
                    val bytes = try {
                        val targetW = maxWidth.coerceIn(240, 1080)
                        val target = if (bitmap.width > targetW) {
                            val targetH = (bitmap.height * (targetW.toFloat() / bitmap.width)).toInt().coerceAtLeast(1)
                            Bitmap.createScaledBitmap(bitmap, targetW, targetH, true).also { scaled = it }
                        } else {
                            bitmap
                        }
                        ByteArrayOutputStream().use { out ->
                            target.compress(Bitmap.CompressFormat.JPEG, quality.coerceIn(30, 90), out)
                            out.toByteArray()
                        }
                    } catch (_: Throwable) {
                        null
                    } finally {
                        if (scaled != null && scaled !== bitmap) scaled?.recycle()
                        bitmap.recycle()
                    }
                    mainHandler.post { result.success(bytes) }
                }
            }
        }
    }
}
