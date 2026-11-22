package dev.nanoai.mobile.channels

import android.content.Context
import android.os.Handler
import android.os.Looper
import dev.nanoai.mobile.services.AudioWavConverter
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Fachada de canales de voz `com.nanoai/speech` y `com.nanoai/speech_partial`.
 *
 * QUÉ HACE: enruta llamadas MethodChannel/EventChannel hacia NanoSpeechRecognizerEngine,
 * NanoSpeechPlayback y NanoVoiceNoteRecorder.
 * CÓMO FUNCIONA: mantiene estado único de sesión por Activity y libera todo en close().
 * POR QUÉ: aplica SOLID (SRP) manteniendo cada módulo nativo por debajo de 199 líneas.
 */
class SpeechChannelHandler(
    context: Context,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val CHANNEL_NAME = "com.nanoai/speech"
        const val PARTIAL_CHANNEL_NAME = "com.nanoai/speech_partial"
    }

    private var partialSink: EventChannel.EventSink? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val wavExecutor = Executors.newSingleThreadExecutor()
    private val recognizerEngine = NanoSpeechRecognizerEngine(context) { partialSink }
    private val playback = NanoSpeechPlayback(context)
    private val voiceNotes = NanoVoiceNoteRecorder(context)

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        partialSink = events
    }

    override fun onCancel(arguments: Any?) {
        partialSink = null
    }

    fun close() {
        recognizerEngine.close()
        playback.close()
        voiceNotes.close()
        wavExecutor.shutdownNow()
        partialSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "startListening" -> recognizerEngine.startListening(
                call.argument<String>("language") ?: "es-ES",
                result,
            )
            "speak", "speakAndWait" -> playback.speak(
                call.argument<String>("text").orEmpty(),
                awaitEnd = call.method == "speakAndWait",
                onlineVoice = call.argument<Boolean>("onlineVoice") == true,
                result = result,
            )
            "stopSpeaking" -> {
                playback.stop()
                result.success(null)
            }
            "stop" -> {
                playback.stop()
                recognizerEngine.cancelRecognition()
                result.success(null)
            }
            "isSpeaking" -> result.success(playback.isSpeaking)
            "cancel" -> {
                recognizerEngine.cancelRecognition()
                result.success(null)
            }
            "playAudioFile" -> voiceNotes.playAudioFile(call.argument<String>("path").orEmpty(), result)
            "stopAudioFile" -> voiceNotes.stopAudioFile(result)
            "getAudioDuration" -> voiceNotes.getAudioDuration(call.argument<String>("path").orEmpty(), result)
            "convertAudioToWav" -> {
                val input = call.argument<String>("inputPath").orEmpty()
                val output = call.argument<String>("outputPath").orEmpty()
                // Ejecuta decodificación MediaCodec fuera del Main Thread para prevenir ANR.
                wavExecutor.execute {
                    val ok = try {
                        AudioWavConverter.convertToWav(input, output)
                    } catch (_: Exception) {
                        false
                    }
                    mainHandler.post {
                        if (ok) result.success(output)
                        else result.error("convert_error", "No se pudo convertir audio a WAV", null)
                    }
                }
            }
            "startRecordingAudio" -> voiceNotes.startRecordingAudio(result)
            "stopRecordingAudio" -> voiceNotes.stopRecordingAudio(result)
            "cancelRecordingAudio" -> voiceNotes.cancelRecordingAudio(result)
            else -> result.notImplemented()
        }
    }
}
