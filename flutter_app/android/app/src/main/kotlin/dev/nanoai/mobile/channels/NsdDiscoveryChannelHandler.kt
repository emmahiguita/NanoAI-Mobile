package dev.nanoai.mobile.channels

import android.content.Context
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean

/**
 * QUÉ HACE: Descubre servicios mDNS/DNS‑SD con [NsdManager] (API oficial Android).
 *
 * CÓMO FUNCIONA: Consulta varios tipos comunes en paralelo, acumula los servicios
 * encontrados y responde al vencer el timeout. No resuelve host/puerto para no
 * multiplicar callbacks.
 *
 * POR QUÉ EXISTE: Da inventario mDNS sin root y sin abrir sockets en el puerto 5353.
 */
class NsdDiscoveryChannelHandler(
    context: Context,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "dev.nanoai.mobile/nsd"
        private val DEFAULT_TYPES = listOf(
            "_http._tcp",
            "_https._tcp",
            "_ipp._tcp",
            "_printer._tcp",
            "_airplay._tcp",
            "_raop._tcp",
            "_googlecast._tcp",
            "_smb._tcp",
            "_ssh._tcp",
            "_workstation._tcp",
        )
    }

    private val nsd = context.getSystemService(Context.NSD_SERVICE) as? NsdManager
    private val main = Handler(Looper.getMainLooper())
    private val listeners = mutableListOf<NsdManager.DiscoveryListener>()
    private var pending: MethodChannel.Result? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "discover") {
            result.notImplemented()
            return
        }
        val types = call.argument<List<String>>("types")
            ?.filter { it.isNotBlank() }
            ?.takeIf { it.isNotEmpty() }
            ?: DEFAULT_TYPES
        val timeout = (call.argument<Int>("timeoutMs") ?: 2500).coerceIn(500, 10000)
        discover(types, timeout, result)
    }

    /** Lanza los listeners y resuelve con los servicios hallados al vencer el timeout. */
    private fun discover(
        types: List<String>,
        timeoutMs: Int,
        result: MethodChannel.Result,
    ) {
        val manager = nsd
        if (manager == null) {
            result.error("NSD_UNAVAILABLE", "NsdManager no disponible", null)
            return
        }
        if (pending != null) {
            result.error("NSD_BUSY", "Otra búsqueda mDNS sigue abierta", null)
            return
        }
        pending = result
        val found = linkedMapOf<String, Map<String, Any?>>()
        val replied = AtomicBoolean(false)
        for (type in types) {
            val listener = object : NsdManager.DiscoveryListener {
                override fun onDiscoveryStarted(serviceType: String) {}
                override fun onStartDiscoveryFailed(serviceType: String, errorCode: Int) {}
                override fun onStopDiscoveryFailed(serviceType: String, errorCode: Int) {}
                override fun onDiscoveryStopped(serviceType: String) {}
                override fun onServiceLost(service: NsdServiceInfo) {}
                override fun onServiceFound(service: NsdServiceInfo) {
                    val key = "${service.serviceName}|${service.serviceType}"
                    main.post {
                        found[key] = mapOf(
                            "name" to service.serviceName,
                            "type" to service.serviceType,
                        )
                    }
                }
            }
            listeners.add(listener)
            try {
                manager.discoverServices(type, NsdManager.PROTOCOL_DNS_SD, listener)
            } catch (_: Throwable) {
                // Tipo no soportado o discovery ya activo: se ignora.
            }
        }
        main.postDelayed({
            if (replied.compareAndSet(false, true)) {
                stopAll()
                pending = null
                result.success(found.values.toList())
            }
        }, timeoutMs.toLong())
    }

    private fun stopAll() {
        val manager = nsd ?: return
        for (listener in listeners) {
            try {
                manager.stopServiceDiscovery(listener)
            } catch (_: Throwable) {
                // Listener ya detenido o servicio no disponible.
            }
        }
        listeners.clear()
    }

    /** Detiene búsquedas y libera el resultado pendiente al destruir la Activity. */
    fun close() {
        stopAll()
        pending?.error("activity_destroyed", "Activity destruida antes de responder mDNS", null)
        pending = null
    }
}
