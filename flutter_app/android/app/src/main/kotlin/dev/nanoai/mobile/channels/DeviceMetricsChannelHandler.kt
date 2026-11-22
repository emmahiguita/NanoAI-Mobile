package dev.nanoai.mobile.channels

import dev.nanoai.mobile.DeviceMetricsProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Handler dedicado para el canal de métricas del dispositivo.
 * Usa un executor de hilo único daemon para evitar la creación y recolección
 * de basura recurrente de hilos del sistema operativo en cada muestreo.
 */
class DeviceMetricsChannelHandler(
    private val deviceMetricsProvider: DeviceMetricsProvider,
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
                result.success(deviceMetricsProvider.getDeviceMetrics())
            }
            "getDeviceIdentity" -> executor.execute {
                result.success(deviceMetricsProvider.getDeviceIdentity())
            }
            else -> result.notImplemented()
        }
    }
}
