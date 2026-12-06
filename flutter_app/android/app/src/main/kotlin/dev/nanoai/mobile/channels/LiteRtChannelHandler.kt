package dev.nanoai.mobile.channels

import android.content.Context
import android.os.Handler
import android.util.Log
import dev.nanoai.mobile.runtime.HardwareTuningProfile
import dev.nanoai.mobile.runtime.NanoModelRuntimeSupervisor
import dev.nanoai.mobile.telemetry.HardwareCapabilityProbe
import dev.nanoai.mobile.telemetry.LiteRtTelemetry
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.*
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean

/**
 * LiteRtChannelHandler — Puente MethodChannel y EventChannel entre Dart y LiteRT.
 * QUÉ: Recibe peticiones de Flutter ("initialize", "generate", "release", "cancel", "getMetrics").
 * CÓMO: Delega al supervisor singleton [supervisor] y expone telemetría y perfiles de hardware.
 */
class LiteRtChannelHandler(
    private val context: Context,
    private val ioScope: CoroutineScope,
    private val mainHandler: Handler,
    private val supervisor: NanoModelRuntimeSupervisor,
    private val performanceEngine: dev.nanoai.mobile.performance.NanoPerformanceEngine? = null,
    private val thermalMonitor: dev.nanoai.mobile.performance.NanoThermalMonitor? = null,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val METHOD_CHANNEL_NAME = "com.nanoai/litert"
        const val STREAM_CHANNEL_NAME = "com.nanoai/litert_stream"
    }

    @Volatile private var sink: EventChannel.EventSink? = null
    private val requests = ConcurrentHashMap<String, AtomicBoolean>()

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> result.success(
                mapOf(
                    "supported" to true,
                    "hasGpuOpenCl" to listOf("/vendor/lib64/libOpenCL.so", "/system/lib64/libOpenCL.so")
                        .any { File(it).exists() }
                )
            )
            "cancel" -> cancelAsync(call.argument<String>("requestId"), result)
            "getMetrics" -> result.success(supervisor.getMetrics())
            "status" -> result.success(supervisor.status())
            "getHardwareProfile" -> result.success(HardwareCapabilityProbe.probe(context))
            "getTelemetrySummary" -> result.success(LiteRtTelemetry.getSummary())
            "getTelemetryEvents" -> {
                val limit = call.argument<Int>("limit") ?: 50
                result.success(LiteRtTelemetry.getRecentEvents(limit))
            }
            "clearTelemetry" -> {
                LiteRtTelemetry.clear()
                result.success(true)
            }
            "enableTelemetry" -> {
                val enable = call.argument<Boolean>("enabled") ?: true
                LiteRtTelemetry.enabled = enable
                result.success(LiteRtTelemetry.enabled)
            }
            "initialize", "release", "generate" -> {
                val requestId = if (call.method == "generate") call.argument<String>("requestId") else null
                val cancelled = AtomicBoolean(false)
                if (requestId != null && requests.putIfAbsent(requestId, cancelled) != null) {
                    result.error("duplicate_request", "requestId LiteRT repetido", null)
                    return
                }
                ioScope.launch(Dispatchers.IO) {
                    try {
                        val response = when (call.method) {
                            "initialize" -> {
                                val userThreads = call.argument<Int>("threads")
                                val thermalScale = thermalMonitor?.let {
                                    it.getRecommendedThreadScale(it.getCurrentStatus())
                                } ?: 1.0
                                val effectiveThreads = userThreads?.coerceIn(1, 8)
                                    ?: HardwareTuningProfile.optimalLiteRtThreads(context, thermalScale)
                                val modelPath = call.argument<String>("modelPath") ?: error("Falta modelPath")
                                val backend = HardwareTuningProfile.resolveLiteRtBackend(
                                    context,
                                    call.argument<String>("backend"),
                                )
                                val (owner, _) = supervisor.ensureReady(modelPath, backend, effectiveThreads)
                                mapOf("success" to true, "backend" to owner.backend, "modelPath" to owner.modelPath)
                            }
                            "release" -> {
                                supervisor.unload()
                                true
                            }
                            else -> {
                                val startNs = System.nanoTime()
                                val lane = dev.nanoai.mobile.performance.NanoPerformanceEngine.LANE_INFERENCE
                                performanceEngine?.registerWorkerThreads(intArrayOf(android.os.Process.myTid()), lane)
                                val mode = if (HardwareTuningProfile.shouldUseTurboMode(context)) {
                                    dev.nanoai.mobile.performance.NanoPerformanceEngine.MODE_TURBO
                                } else {
                                    dev.nanoai.mobile.performance.NanoPerformanceEngine.MODE_BALANCED
                                }
                                performanceEngine?.setMode(mode, lane)
                                try {
                                    supervisor.generate(call.arguments as? Map<*, *> ?: emptyMap<Any, Any>(), cancelled) { event ->
                                        mainHandler.post { sink?.success(event) }
                                    }
                                } finally {
                                    val durationNs = System.nanoTime() - startNs
                                    performanceEngine?.reportActualWorkDuration(durationNs, lane)
                                    // Race-to-Idle: cierra solo el carril de inferencia sin pisar navegador/UI.
                                    performanceEngine?.enterIdlePowerSave(lane)
                                }
                            }
                        }
                        mainHandler.post { result.success(response) }
                    } catch (error: Exception) {
                        val id = call.argument<String>("requestId")
                        Log.e("LiteRtChannel", "Fallo en ${call.method}", error)
                        mainHandler.post {
                            if (id != null) {
                                sink?.success(mapOf("requestId" to id, "error" to (error.message ?: "Fallo LiteRT"), "stop" to true))
                            }
                            result.error("litert_failed", error.message, null)
                        }
                    } finally {
                        if (requestId != null) requests.remove(requestId, cancelled)
                    }
                }
            }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        close()
    }

    fun close() {
        sink = null
        for ((id, cancelled) in requests) {
            cancelled.set(true)
            supervisor.cancelInference(id)
        }
        requests.clear()
    }

    private fun cancelAsync(id: String?, result: MethodChannel.Result? = null) {
        var found = false
        for ((key, flag) in requests) if (id == null || key == id) {
            flag.set(true)
            supervisor.cancelInference(key)
            found = true
        }
        result?.success(found)
    }
}
