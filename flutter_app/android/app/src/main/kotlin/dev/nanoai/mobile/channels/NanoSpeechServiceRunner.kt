package dev.nanoai.mobile.channels

import android.content.ComponentName
import android.content.Context
import android.os.Handler
import android.speech.SpeechRecognizer
import android.util.Log

/**
 * QUÉ HACE: Ejecuta la cadena ordenada de servicios Android [SpeechRecognizer] cuando
 * el reconocimiento no utiliza el pipe `EXTRA_AUDIO_SOURCE` de Android 13+.
 *
 * CÓMO FUNCIONA: Crea instancias por componente de servicio con listener N-best,
 * intenta el siguiente motor ante fallos recuperables y rescata el mejor parcial ante
 * `ERROR_NO_MATCH` o `ERROR_SPEECH_TIMEOUT`.
 *
 * POR QUÉ EXISTE: Separa el bucle de fallback entre servicios ASR del coordinador
 * principal [NanoSpeechRecognizerEngine] para mantener ambos archivos `< 200` líneas.
 */
internal object NanoSpeechServiceRunner {
    private const val TAG = "NanoSpeech"
    private const val COMPLETE_SILENCE_MS = 3400
    private const val POSSIBLY_COMPLETE_SILENCE_MS = 2400

    /** Intenta secuencialmente los servicios ASR desde [index] hasta obtener texto o agotar la lista. */
    fun startWithService(
        context: Context,
        mainHandler: Handler,
        services: List<ComponentName?>,
        index: Int,
        language: String,
        biasing: List<String>,
        isStillActive: () -> Boolean,
        hasWorkingService: () -> Boolean,
        onRecognizerCreated: (SpeechRecognizer) -> Unit,
        onRecognizerReleased: (SpeechRecognizer) -> Unit,
        onWorkingService: (Pair<String, ComponentName?>) -> Unit,
        onPartial: (Any) -> Unit,
        onFinalSuccess: (String?) -> Unit,
        onFinalError: (String, String) -> Unit,
    ) {
        if (index >= services.size) {
            onFinalError("speech_unavailable", "ningún motor respondió")
            return
        }
        val service = services[index]
        val rec = if (service == null) {
            SpeechRecognizer.createSpeechRecognizer(context)
        } else {
            SpeechRecognizer.createSpeechRecognizer(context, service)
        }
        onRecognizerCreated(rec)
        rec.setRecognitionListener(
            NanoSpeechNBestPicker.createListener(
                biasing = biasing,
                onPartial = onPartial,
                onRms = onPartial,
                onFinal = { text ->
                    onRecognizerReleased(rec)
                    mainHandler.post {
                        if (!isStillActive()) return@post
                        if (text.isNotBlank()) {
                            onWorkingService(language to service)
                            onPartial(text)
                        }
                        onFinalSuccess(text.ifEmpty { null })
                    }
                },
                onError = { error, bestPartial ->
                    Log.d(TAG, "onError code=$error (motor ${index + 1}/${services.size})")
                    onRecognizerReleased(rec)
                    mainHandler.post {
                        if (!isStillActive()) return@post
                        if (error == SpeechRecognizer.ERROR_NO_MATCH ||
                            error == SpeechRecognizer.ERROR_SPEECH_TIMEOUT
                        ) {
                            if (bestPartial.isNotBlank()) {
                                onWorkingService(language to service)
                                onFinalSuccess(bestPartial)
                                return@post
                            }
                            if (hasWorkingService()) {
                                onFinalSuccess(null)
                                return@post
                            }
                        }
                        if (index + 1 < services.size) {
                            startWithService(
                                context, mainHandler, services, index + 1, language, biasing,
                                isStillActive, hasWorkingService, onRecognizerCreated,
                                onRecognizerReleased, onWorkingService, onPartial,
                                onFinalSuccess, onFinalError,
                            )
                        } else {
                            onFinalError("speech_error", "code=$error")
                        }
                    }
                },
            ),
        )
        rec.startListening(
            NanoSpeechNBestPicker.buildIntent(
                language,
                biasing,
                COMPLETE_SILENCE_MS,
                POSSIBLY_COMPLETE_SILENCE_MS,
            ),
        )
    }
}
