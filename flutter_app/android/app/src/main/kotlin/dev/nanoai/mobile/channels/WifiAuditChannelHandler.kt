// WifiAuditChannelHandler.kt — Inspector pasivo nativo de Wi-Fi para Nano Security Engine.
// QUÉ HACE: Expone información real de la conexión Wi-Fi activa (IP, gateway, DNS, banda, señal)
//   y redes cercanas visibles (SSID, BSSID, canal, dBm y cifrado WPA3/WPA2/WEP/Abierta).
// CÓMO FUNCIONA: Usa `ConnectivityManager` y `WifiManager.scanResults` respetando el permiso de
//   ubicación de Android sin root, sin inyección de tramas ni monitor mode.
// POR QUÉ EXISTE: Permite auditar la seguridad Wi-Fi del entorno propio desde Bot Studio (< 150L).
package dev.nanoai.mobile.channels

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.wifi.ScanResult
import android.net.wifi.WifiManager
import android.os.SystemClock
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.net.Inet4Address

class WifiAuditChannelHandler(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "dev.nanoai.mobile/wifi_audit"
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "auditWifi") {
            result.notImplemented()
            return
        }
        try {
            result.success(collectWifiAudit())
        } catch (e: Exception) {
            result.error("WIFI_AUDIT_ERR", e.message ?: "Error leyendo Wi-Fi", null)
        }
    }

    @Suppress("DEPRECATION")
    private fun collectWifiAudit(): Map<String, Any?> {
        val appCtx = activity.applicationContext
        val hasFine = ContextCompat.checkSelfPermission(
            appCtx,
            Manifest.permission.ACCESS_FINE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED

        // El permiso se solicita antes, desde Dart (requestWifiAudit), para no leer
        // resultados vacíos mientras el diálogo sigue abierto.
        val wifiMgr = appCtx.getSystemService(Context.WIFI_SERVICE) as? WifiManager
        val connMgr = appCtx.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        val linkProps = connMgr?.activeNetwork?.let { connMgr.getLinkProperties(it) }

        val ipv4 = linkProps?.linkAddresses
            ?.mapNotNull { it.address as? Inet4Address }
            ?.mapNotNull { it.hostAddress }
            ?: emptyList()
        val gateways = linkProps?.routes
            ?.filter { it.isDefaultRoute }
            ?.mapNotNull { it.gateway?.hostAddress }
            ?: emptyList()
        val dns = linkProps?.dnsServers?.mapNotNull { it.hostAddress } ?: emptyList()

        val info = if (hasFine) wifiMgr?.connectionInfo else null
        val activeMap = mapOf(
            "wifiEnabled" to (wifiMgr?.isWifiEnabled == true),
            "ssid" to (info?.ssid?.trim('"') ?: "(requiere permiso de ubicación)"),
            "bssid" to (info?.bssid ?: ""),
            "rssiDbm" to (info?.rssi ?: 0),
            "linkSpeedMbps" to (info?.linkSpeed ?: 0),
            "frequencyMhz" to (info?.frequency ?: 0),
            "securityType" to WifiBeaconInspector.currentSecurityTypeLabel(info),
            "ipv4" to ipv4,
            "gateways" to gateways,
            "dns" to dns,
        )

        var scanStarted = false
        var scanAgeMs = -1L
        val networks: List<Map<String, Any?>> = if (hasFine && wifiMgr != null) {
            // startScan() solo entrega datos frescos en foreground y sujeto al throttling del OS;
            // si el sistema lo rechaza se usa la caché, pero se informa su antigüedad real.
            scanStarted = runCatching { wifiMgr.startScan() }.getOrDefault(false)
            val cached = runCatching { wifiMgr.scanResults }.getOrDefault(emptyList())
            scanAgeMs = newestScanAgeMs(cached)
            cached.sortedByDescending { it.level }
                .take(20)
                .map { formatScanResult(it) }
        } else {
            emptyList()
        }

        return mapOf(
            "hasLocationPermission" to hasFine,
            "scanStarted" to scanStarted,
            "scanAgeMs" to scanAgeMs,
            "active" to activeMap,
            "networks" to networks,
        )
    }

    /** Antigüedad del resultado más reciente en ms; -1 cuando no hay datos. */
    private fun newestScanAgeMs(results: List<ScanResult>): Long {
        if (results.isEmpty()) return -1
        val nowUs = SystemClock.elapsedRealtimeNanos() / 1000
        return (nowUs - results.maxOf { it.timestamp }).coerceAtLeast(0)
    }

    @Suppress("DEPRECATION")
    private fun formatScanResult(sr: ScanResult): Map<String, Any?> {
        val caps = sr.capabilities ?: ""
        val security = classifySecurity(caps)
        val freq = sr.frequency
        val band = when {
            freq in 2400..2500 -> "2.4 GHz"
            freq in 4900..5900 -> "5 GHz"
            freq >= 5925 -> "6 GHz"
            else -> "${freq} MHz"
        }
        return mapOf(
            "ssid" to (sr.SSID?.takeIf { it.isNotBlank() } ?: "<Oculta>"),
            "bssid" to (sr.BSSID ?: ""),
            "rssiDbm" to sr.level,
            "frequencyMhz" to freq,
            "band" to band,
            "channel" to freqToChannel(freq),
            "security" to security,
            "pmf" to classifyPmf(caps),
            "wifiStandard" to WifiBeaconInspector.wifiStandardLabel(sr),
            "channelWidth" to WifiBeaconInspector.channelWidthLabel(sr),
            "wpsEnabled" to WifiBeaconInspector.hasWpsElement(sr),
            "capabilities" to caps,
        )
    }

    private fun classifySecurity(caps: String): String {
        val u = caps.uppercase()
        return when {
            // OWE debe evaluarse antes que RSN: sus capabilities contienen RSN y se
            // clasificaría erróneamente como WPA2.
            u.contains("OWE") -> "OWE (Abierta cifrada)"
            u.contains("SAE") && (u.contains("WPA2") || u.contains("RSN")) -> "WPA2/WPA3"
            u.contains("SAE") || u.contains("WPA3") -> "WPA3"
            u.contains("WPA2") && u.contains("TKIP") -> "WPA2-TKIP [DÉBIL]"
            u.contains("WPA2") || u.contains("RSN") -> "WPA2"
            u.contains("WPA") -> "WPA (legado)"
            u.contains("WEP") -> "WEP [INSEGURO]"
            else -> "ABIERTA [INSEGURO]"
        }
    }

    /** PMF (802.11w): MFPR = obligatorio, MFPC = capaz/opcional, ausente = no. */
    private fun classifyPmf(caps: String): String = when {
        caps.contains("MFPR", ignoreCase = true) -> "Obligatorio"
        caps.contains("MFPC", ignoreCase = true) -> "Opcional"
        else -> "No"
    }

    private fun freqToChannel(freq: Int): Int = when {
        freq == 2484 -> 14
        freq in 2412..2472 -> (freq - 2407) / 5
        freq in 5170..5825 -> (freq - 5000) / 5
        freq in 5955..7115 -> (freq - 5950) / 5
        else -> 0
    }
}
