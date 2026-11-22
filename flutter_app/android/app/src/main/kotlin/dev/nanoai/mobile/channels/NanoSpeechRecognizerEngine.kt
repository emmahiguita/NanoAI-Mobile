package dev.nanoai.mobile.channels

import android.Manifest
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognitionService
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.util.Log
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Motor de reconocimiento de voz con cadena de fallback on-device, baja latencia
 * de silencio final (0.9s - 1.25s) y rescate de transcripción parcial.
 */
internal class NanoSpeechRecognizerEngine(
    private val context: Context,
    private val partialSinkProvider: () -> EventChannel.EventSink?,
) {
    companion object {
        private const val TAG = "NanoSpeech"
        private const val TTS_PACKAGE = "com.google.android.tts"
        private const val COMPLETE_SILENCE_MS = 1250
        private const val POSSIBLY_COMPLETE_SILENCE_MS = 900
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var recognizer: SpeechRecognizer? = null
    private var pendingRecognitionResult: MethodChannel.Result? = null
    private var lastWorkingRecognizer: Pair<String, ComponentName?>? = null

    fun startListening(language: String, result: MethodChannel.Result) {
        if (context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            result.error("mic_permission_denied", "Permiso de micrófono no concedido", null)
            return
        }
        if (!SpeechRecognizer.isRecognitionAvailable(context)) {
            result.error("speech_unavailable", "Reconocimiento de voz no disponible", null)
            return
        }
        cancelRecognition()
        pendingRecognitionResult = result
        val services = recognitionServices()
        val preferred = lastWorkingRecognizer
        val ordered = if (preferred != null && preferred.first == language && preferred.second in services) {
            listOf(preferred.second) + services.filter { it != preferred.second }
        } else {
            services
        }
        startWithService(ordered, 0, language, result)
    }

    fun cancelRecognition() {
        recognizer?.cancel()
        recognizer?.destroy()
        recognizer = null
        pendingRecognitionResult?.success(null)
        pendingRecognitionResult = null
    }

    fun close() {
        pendingRecognitionResult?.error("activity_destroyed", "Pantalla cerrada", null)
        pendingRecognitionResult = null
        recognizer?.destroy()
        recognizer = null
    }

    private fun recognitionServices(): List<ComponentName?> {
        val intent = Intent(RecognitionService.SERVICE_INTERFACE)
        val infos = context.packageManager.queryIntentServices(intent, 0).mapNotNull { it.serviceInfo }
        fun components(list: List<android.content.pm.ServiceInfo>) =
            list.map { ComponentName(it.packageName, it.name) }
        val googleTts = components(infos.filter { it.packageName == TTS_PACKAGE })
        val others = components(infos.filter {
            it.packageName != TTS_PACKAGE && it.packageName != "com.google.android.as"
        })
        val aiai = components(infos.filter { it.packageName == "com.google.android.as" })
        // Prioriza reconocedor por defecto del sistema y Google TTS; evita bloquear con AiAi en Android 15+.
        return (listOf<ComponentName?>(null) + googleTts + others + aiai).distinct()
    }

    private fun buildRecognitionIntent(language: String, minimal: Boolean): Intent =
        Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, language)
            if (!minimal) {
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
                putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, COMPLETE_SILENCE_MS)
                putExtra(
                    RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS,
                    POSSIBLY_COMPLETE_SILENCE_MS,
                )
            }
        }

    private fun startWithService(
        services: List<ComponentName?>,
        serviceIndex: Int,
        language: String,
        result: MethodChannel.Result,
    ) {
        if (serviceIndex >= services.size) {
            finishError(result, "speech_unavailable", "ningún motor respondió")
            return
        }
        val service = services[serviceIndex]
        val rec = if (service == null) SpeechRecognizer.createSpeechRecognizer(context)
        else SpeechRecognizer.createSpeechRecognizer(context, service)
        recognizer = rec
        var lastPartial = ""
        rec.setRecognitionListener(object : RecognitionListener {
            override fun onResults(results: Bundle?) {
                val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                val text = matches?.firstOrNull()?.takeIf { it.isNotBlank() } ?: lastPartial
                rec.destroy()
                if (recognizer === rec) recognizer = null
                mainHandler.post {
                    if (pendingRecognitionResult !== result) return@post
                    if (text.isNotBlank()) lastWorkingRecognizer = language to service
                    partialSinkProvider()?.success(text)
                    finishSuccess(result, text.takeIf { it.isNotEmpty() })
                }
            }

            override fun onPartialResults(partialResults: Bundle?) {
                val partial = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()
                if (!partial.isNullOrBlank()) {
                    lastPartial = partial.trim()
                    mainHandler.post {
                        if (pendingRecognitionResult === result) partialSinkProvider()?.success(lastPartial)
                    }
                }
            }

            override fun onError(error: Int) {
                Log.d(TAG, "onError code=$error (motor ${serviceIndex + 1}/${services.size})")
                rec.destroy()
                if (recognizer === rec) recognizer = null
                mainHandler.post {
                    if (pendingRecognitionResult !== result) return@post
                    if (lastPartial.isNotBlank() &&
                        (error == SpeechRecognizer.ERROR_NO_MATCH || error == SpeechRecognizer.ERROR_SPEECH_TIMEOUT)
                    ) {
                        lastWorkingRecognizer = language to service
                        finishSuccess(result, lastPartial)
                        return@post
                    }
                    if (serviceIndex + 1 < services.size) {
                        startWithService(services, serviceIndex + 1, language, result)
                    } else {
                        finishError(result, "speech_error", "code=$error")
                    }
                }
            }

            override fun onReadyForSpeech(params: Bundle?) {}
            override fun onBeginningOfSpeech() {}
            override fun onRmsChanged(rmsdB: Float) {}
            override fun onBufferReceived(buffer: ByteArray?) {}
            override fun onEndOfSpeech() {}
            override fun onEvent(eventType: Int, params: Bundle?) {}
        })
        val minimal = service == null || service.packageName == TTS_PACKAGE
        rec.startListening(buildRecognitionIntent(language, minimal))
    }

    private fun finishSuccess(result: MethodChannel.Result, text: String?) {
        if (pendingRecognitionResult !== result) return
        pendingRecognitionResult = null
        result.success(text)
    }

    private fun finishError(result: MethodChannel.Result, code: String, message: String) {
        if (pendingRecognitionResult !== result) return
        pendingRecognitionResult = null
        result.error(code, message, null)
    }
}
