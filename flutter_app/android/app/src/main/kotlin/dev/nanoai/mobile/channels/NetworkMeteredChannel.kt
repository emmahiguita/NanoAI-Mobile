package dev.nanoai.mobile.channels

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * NetworkMeteredChannel — Sonda nativa en tiempo real de red medida / datos móviles.
 *
 * QUÉ HACE: Expone a Flutter si la red activa de Android es medida (`isActiveNetworkMetered`
 *   o celular) mediante `MethodChannel` y eventos en vivo por `EventChannel`.
 * CÓMO FUNCIONA: Registra un `ConnectivityManager.NetworkCallback` sobre la red por defecto
 *   y publica transiciones Wi-Fi <-> Datos Móviles en el hilo principal sin polling.
 * POR QUÉ EXISTE: Permite activar Ahorro de Datos automático en 4G/5G sin UI extra (< 120 líneas).
 */
internal class NetworkMeteredChannel(
    context: Context,
    private val mainHandler: Handler,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val METHOD_CHANNEL_NAME = "com.nanoai/network_metered"
        const val EVENT_CHANNEL_NAME = "com.nanoai/network_metered_events"
    }

    private val connectivity =
        context.applicationContext.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
    private val wifiManager =
        context.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
    private var wifiLock: WifiManager.WifiLock? = null
    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private var eventSink: EventChannel.EventSink? = null
    private var callback: ConnectivityManager.NetworkCallback? = null
    @Volatile private var networkEpoch = 0

    fun register(messenger: BinaryMessenger) {
        close()
        methodChannel = MethodChannel(messenger, METHOD_CHANNEL_NAME).apply {
            setMethodCallHandler(this@NetworkMeteredChannel)
        }
        eventChannel = EventChannel(messenger, EVENT_CHANNEL_NAME).apply {
            setStreamHandler(this@NetworkMeteredChannel)
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getNetworkPolicy" -> result.success(snapshot())
            "setWifiLowLatency" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                result.success(setWifiLowLatency(enabled))
            }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        registerCallback()
        events?.success(snapshot())
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
        unregisterCallback()
    }

    private fun snapshot(): Map<String, Any> {
        val cm = connectivity ?: return mapOf("isMetered" to false, "isCellular" to false, "isWifi" to false, "online" to false, "epoch" to networkEpoch)
        val caps = cm.activeNetwork?.let { runCatching { cm.getNetworkCapabilities(it) }.getOrNull() }
        val cellular = caps?.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) == true
        val wifi = caps?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
        val online = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true
        val meteredFlag = runCatching { cm.isActiveNetworkMetered }.getOrDefault(false)
        val notMeteredCap = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED) == true
        val isMetered = meteredFlag || (cellular && !notMeteredCap)
        return mapOf("isMetered" to isMetered, "isCellular" to cellular, "isWifi" to wifi, "online" to online, "epoch" to networkEpoch)
    }

    @Synchronized
    private fun setWifiLowLatency(enabled: Boolean): Boolean {
        if (!enabled) {
            runCatching { if (wifiLock?.isHeld == true) wifiLock?.release() }
            return true
        }
        val wm = wifiManager ?: return false
        if (wifiLock == null) {
            @Suppress("DEPRECATION")
            val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) WifiManager.WIFI_MODE_FULL_LOW_LATENCY else WifiManager.WIFI_MODE_FULL_HIGH_PERF
            wifiLock = runCatching { wm.createWifiLock(mode, "NanoAI:WifiLowLatency").apply { setReferenceCounted(false) } }.getOrNull()
        }
        return runCatching {
            val lock = wifiLock ?: return false
            if (!lock.isHeld) lock.acquire()
            lock.isHeld
        }.getOrDefault(false)
    }

    private fun registerCallback() {
        val cm = connectivity ?: return
        if (callback != null) return
        val cb = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                networkEpoch++
                emitSnapshot()
            }
            override fun onLost(network: Network) = emitSnapshot()
            override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) = emitSnapshot()
        }
        runCatching {
            cm.registerDefaultNetworkCallback(cb)
            callback = cb
        }
    }

    private fun emitSnapshot() {
        val sink = eventSink ?: return
        mainHandler.post { runCatching { sink.success(snapshot()) } }
    }

    private fun unregisterCallback() {
        val cb = callback ?: return
        callback = null
        runCatching { connectivity?.unregisterNetworkCallback(cb) }
    }

    fun close() {
        setWifiLowLatency(false)
        wifiLock = null
        unregisterCallback()
        eventSink = null
        methodChannel?.setMethodCallHandler(null); methodChannel = null
        eventChannel?.setStreamHandler(null); eventChannel = null
    }
}
