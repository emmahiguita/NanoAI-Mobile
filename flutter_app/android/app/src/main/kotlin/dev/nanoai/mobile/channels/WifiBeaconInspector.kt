// WifiBeaconInspector.kt — Inspector de metadatos 802.11 oficiales (API 30-36, sin root).
// QUÉ HACE: Clasifica el estándar Wi-Fi (4/5/6/7), ancho de canal (20-320 MHz), tipo de
//   seguridad real de WifiInfo (API 31+) y detecta WPS activo mediante Information Elements
//   802.11 (Vendor Specific ID 221, OUI Microsoft 00:50:F2:04).
// CÓMO FUNCIONA: Usa únicamente APIs públicas documentadas de Android SDK con guardas de
//   versión `Build.VERSION.SDK_INT` y lectura segura de `ByteBuffer.duplicate()`.
// POR QUÉ EXISTE: Separa el análisis de beacons de WifiAuditChannelHandler para mantener < 199L.
package dev.nanoai.mobile.channels

import android.net.wifi.ScanResult
import android.net.wifi.WifiInfo
import android.os.Build

internal object WifiBeaconInspector {

    /** Estándar Wi-Fi del AP (API 30+): Wi-Fi 4/5/6/7 o Legacy. */
    fun wifiStandardLabel(sr: ScanResult): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return ""
        return when (sr.wifiStandard) {
            ScanResult.WIFI_STANDARD_11BE -> "Wi-Fi 7 (11be)"
            ScanResult.WIFI_STANDARD_11AX -> "Wi-Fi 6 (11ax)"
            ScanResult.WIFI_STANDARD_11AC -> "Wi-Fi 5 (11ac)"
            ScanResult.WIFI_STANDARD_11N -> "Wi-Fi 4 (11n)"
            ScanResult.WIFI_STANDARD_LEGACY -> "Legacy (a/b/g)"
            else -> ""
        }
    }

    /** Ancho de canal anunciado por el AP (20/40/80/160/320 MHz). */
    fun channelWidthLabel(sr: ScanResult): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return ""
        return when (sr.channelWidth) {
            ScanResult.CHANNEL_WIDTH_20MHZ -> "20 MHz"
            ScanResult.CHANNEL_WIDTH_40MHZ -> "40 MHz"
            ScanResult.CHANNEL_WIDTH_80MHZ -> "80 MHz"
            ScanResult.CHANNEL_WIDTH_160MHZ,
            ScanResult.CHANNEL_WIDTH_80MHZ_PLUS_MHZ -> "160 MHz"
            5 -> "320 MHz" // ScanResult.CHANNEL_WIDTH_320MHZ (API 33+)
            else -> ""
        }
    }

    /** Detecta WPS activo en el beacon vía IE 221 (Vendor Specific OUI 00:50:F2 tipo 04). */
    fun hasWpsElement(sr: ScanResult): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return false
        val elements = runCatching { sr.informationElements }.getOrNull() ?: return false
        for (ie in elements) {
            if (ie.id != 221) continue
            val buf = ie.bytes.duplicate()
            if (buf.remaining() < 4) continue
            val b0 = buf.get().toInt() and 0xFF
            val b1 = buf.get().toInt() and 0xFF
            val b2 = buf.get().toInt() and 0xFF
            val b3 = buf.get().toInt() and 0xFF
            if (b0 == 0x00 && b1 == 0x50 && b2 == 0xF2 && b3 == 0x04) {
                return true
            }
        }
        return false
    }

    /** Tipo de seguridad real negociado en la conexión activa (API 31+). */
    fun currentSecurityTypeLabel(info: WifiInfo?): String {
        if (info == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return ""
        return when (info.currentSecurityType) {
            WifiInfo.SECURITY_TYPE_OPEN -> "ABIERTA [INSEGURO]"
            WifiInfo.SECURITY_TYPE_WEP -> "WEP [INSEGURO]"
            WifiInfo.SECURITY_TYPE_PSK -> "WPA2-PSK"
            WifiInfo.SECURITY_TYPE_SAE -> "WPA3-SAE"
            WifiInfo.SECURITY_TYPE_OWE -> "OWE (Abierta cifrada)"
            WifiInfo.SECURITY_TYPE_EAP -> "WPA2/3-Enterprise (EAP)"
            WifiInfo.SECURITY_TYPE_EAP_WPA3_ENTERPRISE_192_BIT -> "WPA3-Enterprise 192-bit"
            WifiInfo.SECURITY_TYPE_PASSPOINT_R3 -> "Passpoint R3 (PMF)"
            else -> "Desconocido"
        }
    }
}
