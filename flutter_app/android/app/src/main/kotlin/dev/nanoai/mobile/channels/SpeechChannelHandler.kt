package dev.nanoai.mobile.channels

import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import dev.nanoai.mobile.services.AudioWavConverter
import dev.nanoai.mobile.services.NanoVoiceForegroundService
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Fachada de canales de voz `com.nanoai/speech` y `com.nanoai/speech_partial`.
 *
 * QUÉ HACE:
 * Enruta llamadas MethodChannel/EventChannel hacia [NanoSpeechRecognizerEngine],
 * [NanoSpeechPlayback], [NanoVoiceNoteRecorder] y [NanoSystemVoiceActions].
 *
 * CÓMO FUNCIONA:
 * Expone `captureUtterancePcm`, `finishListening` (cierre con transcripción sin descarte)
 * y `consumeUntranscribedPcm`, liberando todos los recursos nativos en `close()`.
 *
 * POR QUÉ EXISTE:
 * Centraliza el contrato nativo de audio manteniendo cada componente < 199 líneas (SRP).
 */
class SpeechChannelHandler(
    context: Context,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val CHANNEL_NAME = "com.nanoai/speech"
        const val PARTIAL_CHANNEL_NAME = "com.nanoai/speech_partial"
    }

    private val appContext = context.applicationContext
    private var foregroundActive = false
    private var partialSink: EventChannel.EventSink? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val wavExecutor = Executors.newSingleThreadExecutor()
    private val recognizerEngine = NanoSpeechRecognizerEngine(context) { partialSink }
    private val playback = NanoSpeechPlayback(context)
    private val voiceNotes = NanoVoiceNoteRecorder(context)
    private val systemActions = NanoSystemVoiceActions(context)

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        partialSink = events
    }

    override fun onCancel(arguments: Any?) {
        partialSink = null
    }

    fun close() {
        if (foregroundActive) {
            foregroundActive = false
            NanoVoiceForegroundService.stop(appContext)
        }
        recognizerEngine.close()
        playback.close()
        voiceNotes.close()
        systemActions.close()
        wavExecutor.shutdownNow()
        partialSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "setVoiceSessionActive" -> {
                val active = call.argument<Boolean>("active") == true
                if (active != foregroundActive) {
                    foregroundActive = active
                    if (active) NanoVoiceForegroundService.start(appContext)
                    else NanoVoiceForegroundService.stop(appContext)
                }
                result.success(true)
            }
            "launchAndroidPackage" -> {
                val pkg = call.argument<String>("packageName")?.trim().orEmpty()
                val launched = if (pkg.matches(Regex("[a-zA-Z0-9._]+"))) {
                    val intent = appContext.packageManager.getLaunchIntentForPackage(pkg)?.apply {
                        addFlags(
                            Intent.FLAG_ACTIVITY_NEW_TASK or
                                Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                                Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED,
                        )
                    }
                    intent != null && runCatching { appContext.startActivity(intent); true }.getOrDefault(false)
                } else false
                result.success(launched)
            }
            "captureUtterancePcm" -> recognizerEngine.captureUtterancePcm(
                manualDictation = call.argument<Boolean>("manualDictation") == true,
                result = result,
            )
            "consumeUntranscribedPcm" -> result.success(recognizerEngine.consumeUntranscribedPcm())
            "finishListening" -> {
                recognizerEngine.finishListening()
                result.success(true)
            }
            "startListening" -> {
                val hints = (call.argument<List<*>>("biasingStrings") ?: emptyList<Any>())
                    .mapNotNull { it?.toString()?.trim() }
                    .filter { it.isNotEmpty() }
                val baseVocab = listOf(
                    "Nano", "Oye Nano", "WhatsApp", "abre WhatsApp", "abrir WhatsApp",
                    "Telegram", "abre Telegram", "YouTube", "abre YouTube",
                    "Chrome", "abre Chrome", "Ajustes", "abre Ajustes",
                    "escríbele", "envíalo", "mira mi pantalla", "deja de ver",
                    "vuelve a Nano", "sube volumen", "baja volumen", "linterna",
                )
                recognizerEngine.startListening(
                    call.argument<String>("language") ?: "es-ES",
                    result,
                    (hints + baseVocab).distinct(),
                )
            }
            "speak", "speakAndWait" -> playback.speak(
                call.argument<String>("text").orEmpty(),
                awaitEnd = call.method == "speakAndWait",
                onlineVoice = call.argument<Boolean>("onlineVoice") == true,
                result = result,
            )
            "stopSpeaking" -> { playback.stop(); result.success(null) }
            "stop" -> { playback.stop(); recognizerEngine.cancelRecognition(); result.success(null) }
            "isSpeaking" -> result.success(playback.isSpeaking)
            "cancel" -> { recognizerEngine.cancelRecognition(); result.success(null) }
            "playAudioFile" -> voiceNotes.playAudioFile(
                path = call.argument<String>("path").orEmpty(),
                speed = (call.argument<Number>("speed")?.toFloat()) ?: 1.0f,
                positionMs = call.argument<Int>("positionMs") ?: -1,
                result = result,
            )
            "pauseAudioFile" -> voiceNotes.pauseAudioFile(result)
            "stopAudioFile" -> voiceNotes.stopAudioFile(result)
            "seekAudioFile" -> voiceNotes.seekAudioFile(call.argument<Int>("positionMs") ?: 0, result)
            "setAudioSpeed" -> voiceNotes.setAudioSpeed((call.argument<Number>("speed")?.toFloat()) ?: 1.0f, result)
            "getAudioStatus" -> voiceNotes.getAudioStatus(result)
            "getAudioDuration" -> voiceNotes.getAudioDuration(call.argument<String>("path").orEmpty(), result)
            "convertAudioToWav" -> {
                val input = call.argument<String>("inputPath").orEmpty()
                val output = call.argument<String>("outputPath").orEmpty()
                wavExecutor.execute {
                    val ok = AudioWavConverter.convertToWav(input, output)
                    mainHandler.post {
                        if (ok) result.success(output)
                        else result.error("convert_error", "No se pudo convertir audio a WAV", null)
                    }
                }
            }
            "startRecordingAudio" -> voiceNotes.startRecordingAudio(result)
            "stopRecordingAudio" -> voiceNotes.stopRecordingAudio(result)
            "cancelRecordingAudio" -> voiceNotes.cancelRecordingAudio(result)
            "mediaControl" -> result.success(systemActions.mediaControl(call.argument<String>("action").orEmpty()))
            "volumeControl" -> result.success(
                systemActions.volumeControl(call.argument<String>("action").orEmpty(), call.argument<String>("stream")),
            )
            "setTorch" -> result.success(systemActions.setTorch(call.argument<Boolean>("enabled") == true))
            "getBatteryStatus" -> result.success(systemActions.getBatteryStatus())
            "setTimer" -> result.success(
                systemActions.setTimer(call.argument<Int>("seconds") ?: 0, call.argument<String>("label")),
            )
            "setAlarm" -> result.success(
                systemActions.setAlarm(
                    call.argument<Int>("hour") ?: -1,
                    call.argument<Int>("minute") ?: -1,
                    call.argument<String>("label"),
                ),
            )
            "dialNumber" -> result.success(systemActions.dialNumber(call.argument<String>("phone").orEmpty()))
            "getNetworkTransport" -> result.success(systemActions.getNetworkTransport())
            "captureScreenJpeg" -> systemActions.captureScreenJpeg(
                call.argument<Int>("maxWidth") ?: 540,
                call.argument<Int>("quality") ?: 58,
                result,
            )
            else -> result.notImplemented()
        }
    }
}
