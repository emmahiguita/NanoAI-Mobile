package dev.nanoai.mobile.channels

import android.os.Handler
import android.os.Looper
import dev.nanoai.mobile.DeviceMetricsProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Handler dedicado para el canal de métricas del dispositivo.
 * Usa un executor de hilo único daemon y responde siempre en el hilo principal Android.
 */
class DeviceMetricsChannelHandler(
    private val deviceMetricsProvider: DeviceMetricsProvider,
    private val mainHandler: Handler = Handler(Looper.getMainLooper()),
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.nanoai/device_metrics"
    }

    private val executor = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "nano-metrics-worker").apply { isDaemon = true }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getMetrics" -> executor.execute {
                try {
                    val metrics = deviceMetricsProvider.getDeviceMetrics()
                    mainHandler.post { result.success(metrics) }
                } catch (e: Exception) {
                    mainHandler.post { result.error("METRICS_ERR", e.message ?: "error", null) }
                }
            }
            "getDeviceIdentity" -> executor.execute {
                try {
                    val identity = deviceMetricsProvider.getDeviceIdentity()
                    mainHandler.post { result.success(identity) }
                } catch (e: Exception) {
                    mainHandler.post { result.error("METRICS_ERR", e.message ?: "error", null) }
                }
            }
            else -> result.notImplemented()
        }
    }

    fun close() {
        executor.shutdownNow()
    }
}
