package dev.nanoai.mobile.channels

import android.Manifest
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.wifi.WifiManager
import android.os.Build

/**
 * QUÉ HACE: Lee de forma pasiva el estado factual de hardware y conectividad del
 * dispositivo (audio activo, Bluetooth, Wi-Fi, red móvil, Ethernet y acceso a Internet).
 *
 * CÓMO FUNCIONA: Consulta los servicios del sistema (`AudioManager`, `BluetoothManager`,
 * `ConnectivityManager` y `WifiManager`) protegiendo cada lectura con degradación segura
 * cuando faltan permisos en Android 12+ (`BLUETOOTH_CONNECT`).
 *
 * POR QUÉ EXISTE: Separa la telemetría pasiva del sistema del enrutamiento de permisos
 * en [DevicePermissionsChannelHandler] para mantener ambos módulos cohesivos y `< 200` líneas.
 */
internal object DeviceSystemStateReader {

    /** Devuelve un mapa serializable para Flutter con el estado actual de red y audio. */
    fun read(appContext: Context): Map<String, Any?> {
        val mediaPlaying = try {
            (appContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager).isMusicActive
        } catch (_: Throwable) {
            false
        }
        val bluetoothEnabled = readBluetoothEnabled(appContext)

        val cm = appContext.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        val activeNetwork = cm?.activeNetwork
        val caps = activeNetwork?.let { cm.getNetworkCapabilities(it) }
        val wifiConnected = caps?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
        val cellularConnected = caps?.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) == true
        val ethernetConnected = caps?.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) == true
        val isOnline = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true

        val wifiManager = appContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
        val wifiEnabled = try {
            wifiManager?.isWifiEnabled == true || wifiConnected
        } catch (_: Throwable) {
            wifiConnected
        }

        return mapOf(
            "mediaPlaying" to mediaPlaying,
            "bluetoothEnabled" to bluetoothEnabled,
            "wifiEnabled" to wifiEnabled,
            "wifiConnected" to wifiConnected,
            "cellularConnected" to cellularConnected,
            "ethernetConnected" to ethernetConnected,
            "isOnline" to isOnline,
        )
    }

    private fun readBluetoothEnabled(appContext: Context): Boolean? = try {
        val bm = appContext.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        val adapter = bm?.adapter ?: BluetoothAdapter.getDefaultAdapter()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (appContext.checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) ==
                PackageManager.PERMISSION_GRANTED
            ) {
                adapter?.isEnabled
            } else {
                null
            }
        } else {
            adapter?.isEnabled
        }
    } catch (_: Throwable) {
        null
    }
}
