package dev.nanoai.mobile.channels

import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.media.AudioRecordingConfiguration
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log

/**
 * Monitor de estado del micrófono y cambios de ruta de audio (llamadas, WhatsApp, Bluetooth).
 *
 * QUÉ HACE:
 * Observa en tiempo real si Android silencia temporalmente el micrófono de Nano (por ejemplo,
 * al entrar una llamada o grabar una nota de voz en otra app) y detecta cuándo se conectan o
 * desconectan audífonos cableados, USB o Bluetooth.
 *
 * CÓMO FUNCIONA:
 * Registra `AudioManager.AudioRecordingCallback` (verifica `isClientSilenced` en API 29+ para
 * el `audioSessionId` activo) y `AudioDeviceCallback` en el hilo principal. En `stop()`
 * desregistra ambos listeners para garantizar cero fugas de memoria o callbacks zombi.
 *
 * POR QUÉ EXISTE:
 * Permite a [NanoLiveAudioDuplexEngine] pausar limpiamente ante interrupciones del sistema y
 * recuperar el micrófono y la ruta de salida automáticamente sin reiniciar la sesión (< 130 líneas).
 */
internal class NanoAudioRouteMonitor(
    private val audioManager: AudioManager?,
    private val onSilencedChanged: (Boolean) -> Unit,
    private val onRouteChanged: () -> Unit,
) {
    companion object {
        private const val TAG = "NanoAudioRoute"
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var activeSessionId: Int = -1
    private var lastSilenced: Boolean = false
    private var registered = false

    private val recordingCallback: AudioManager.AudioRecordingCallback? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            object : AudioManager.AudioRecordingCallback() {
                override fun onRecordingConfigChanged(configs: MutableList<AudioRecordingConfiguration>?) {
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return
                    val match = configs?.firstOrNull { it.clientAudioSessionId == activeSessionId }
                    val silenced = match?.isClientSilenced == true
                    if (silenced != lastSilenced) {
                        lastSilenced = silenced
                        Log.i(TAG, "micrófono silenciado por sistema=$silenced (session=$activeSessionId)")
                        onSilencedChanged(silenced)
                    }
                }
            }
        } else {
            null
        }

    private val deviceCallback = object : AudioDeviceCallback() {
        override fun onAudioDevicesAdded(addedDevices: Array<out AudioDeviceInfo>?) {
            if (addedDevices.isNullOrEmpty()) return
            if (addedDevices.any(::isVoiceRouteDevice)) {
                Log.d(TAG, "dispositivo de audio conectado -> reevaluando ruta")
                onRouteChanged()
            }
        }

        override fun onAudioDevicesRemoved(removedDevices: Array<out AudioDeviceInfo>?) {
            if (removedDevices.isNullOrEmpty()) return
            if (removedDevices.any(::isVoiceRouteDevice)) {
                Log.d(TAG, "dispositivo de audio desconectado -> reevaluando ruta")
                onRouteChanged()
            }
        }
    }

    /** Inicia la vigilancia del `audioSessionId` del `AudioRecord` y los dispositivos conectados. */
    fun start(sessionId: Int) {
        val manager = audioManager ?: return
        activeSessionId = sessionId
        lastSilenced = false
        if (registered) return
        registered = true
        runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && recordingCallback != null) {
                manager.registerAudioRecordingCallback(recordingCallback, mainHandler)
            }
            manager.registerAudioDeviceCallback(deviceCallback, mainHandler)
        }
    }

    /** Detiene y desregistra todos los callbacks del sistema de forma determinista. */
    fun stop() {
        if (!registered) return
        registered = false
        activeSessionId = -1
        lastSilenced = false
        val manager = audioManager ?: return
        runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && recordingCallback != null) {
                manager.unregisterAudioRecordingCallback(recordingCallback)
            }
            manager.unregisterAudioDeviceCallback(deviceCallback)
        }
    }

    private fun isVoiceRouteDevice(info: AudioDeviceInfo): Boolean =
        info.type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
            info.type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES ||
            info.type == AudioDeviceInfo.TYPE_USB_HEADSET ||
            info.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO ||
            info.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
            (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && info.type == AudioDeviceInfo.TYPE_BLE_HEADSET)
}
