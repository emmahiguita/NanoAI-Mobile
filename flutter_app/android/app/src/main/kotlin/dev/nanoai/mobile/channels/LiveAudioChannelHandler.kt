package dev.nanoai.mobile.channels

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Fachada de canales `com.nanoai/live_audio` y `com.nanoai/live_audio_mic`.
 *
 * QUÉ HACE: expone captura/reproducción PCM full-duplex desde Dart.
 * CÓMO FUNCIONA: delega en NanoLiveAudioDuplexEngine con verificación RECORD_AUDIO.
 * POR QUÉ: desacopla el ciclo de vida de la Activity del streaming bidireccional.
 */
class LiveAudioChannelHandler(
    private val context: Context,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val CHANNEL_NAME = "com.nanoai/live_audio"
        const val MIC_STREAM_NAME = "com.nanoai/live_audio_mic"
    }

    private var micSink: EventChannel.EventSink? = null
    private val engine = NanoLiveAudioDuplexEngine(context) { micSink }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        micSink = events
    }

    override fun onCancel(arguments: Any?) {
        micSink = null
    }

    fun close() {
        engine.stop()
        micSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "startDuplex" -> {
                val captureMic = call.argument<Boolean>("captureMic") != false
                if (captureMic &&
                    context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED
                ) {
                    result.error("mic_permission_denied", "Permiso de micrófono no concedido", null)
                    return
                }
                result.success(engine.start(captureMic = captureMic))
            }
            "writePcm" -> {
                val pcm = call.argument<ByteArray>("pcm")
                if (pcm == null) {
                    result.success(false)
                    return
                }
                result.success(engine.writePcm(pcm))
            }
            "flushOutput" -> {
                engine.flushOutput()
                result.success(true)
            }
            "stopDuplex" -> {
                engine.stop()
                result.success(true)
            }
            "isRunning" -> result.success(engine.isRunning)
            else -> result.notImplemented()
        }
    }
}
