package dev.nanoai.mobile.channels

import android.Manifest
import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * QUÉ HACE: Coordina la captura PCM 16 kHz con VAD adaptativo y el reconocimiento ASR
 * nativo de Android priorizando `GoogleTTSRecognitionService`.
 *
 * CÓMO FUNCIONA: Distingue `finishListening()` (transcribir lo hablado) de
 * `cancelRecognition()` (abortar), conserva `lastUntranscribedPcm` si el pipe OEM
 * falla y delega el fallback entre servicios [SpeechRecognizer] a [NanoSpeechServiceRunner].
 *
 * POR QUÉ EXISTE: Evita pérdida de frases, contaminación del stream parcial e hilos
 * zombi manteniendo el coordinador por debajo de 200 líneas.
 */
internal class NanoSpeechRecognizerEngine(
    private val context: Context,
    private val partialSinkProvider: () -> EventChannel.EventSink?,
) {
    companion object {
        private const val TTS_PACKAGE = "com.google.android.tts"
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val vadExecutor = Executors.newSingleThreadExecutor()
    private var recognizer: SpeechRecognizer? = null
    private var activeVad: NanoContinuousVadCapture? = null
    private var pendingResult: MethodChannel.Result? = null
    private var lastWorkingService: Pair<String, ComponentName?>? = null
    private var pipeSupported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU
    @Volatile private var lastUntranscribedPcm: ByteArray? = null

    /** Devuelve y limpia cualquier bloque PCM que el pipe OEM rechazó transcribir. */
    fun consumeUntranscribedPcm(): ByteArray? = lastUntranscribedPcm.also { lastUntranscribedPcm = null }

    /** Captura una frase o párrafo completo en PCM 16 kHz vía VAD adaptativo. */
    fun captureUtterancePcm(manualDictation: Boolean, result: MethodChannel.Result) {
        val rescued = consumeUntranscribedPcm()
        if (rescued != null && rescued.isNotEmpty()) return result.success(rescued)
        if (context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            return result.error("mic_permission_denied", "Permiso de micrófono no concedido", null)
        }
        cancelRecognition()
        pendingResult = result
        val vad = NanoContinuousVadCapture(manualDictation = manualDictation).also { activeVad = it }
        vadExecutor.execute {
            val pcm = vad.captureUtterance(
                onRms = { rms -> emitEventIfActive(result, rms) },
                onSpeechStarted = { emitEventIfActive(result, mapOf("status" to "speech_started")) },
            )
            mainHandler.post {
                if (activeVad === vad) activeVad = null
                if (pendingResult === result) {
                    pendingResult = null
                    result.success(pcm)
                }
            }
        }
    }

    /** Inicia escucha nativa y entrega el texto final reconocido en [result]. */
    fun startListening(
        language: String,
        result: MethodChannel.Result,
        biasingStrings: List<String> = emptyList(),
    ) {
        if (context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            return result.error("mic_permission_denied", "Permiso de micrófono no concedido", null)
        }
        if (!SpeechRecognizer.isRecognitionAvailable(context)) {
            return result.error("speech_unavailable", "Reconocimiento de voz no disponible", null)
        }
        cancelRecognition()
        lastUntranscribedPcm = null
        pendingResult = result
        val ordered = NanoSpeechNBestPicker.orderedServices(context, language, lastWorkingService, TTS_PACKAGE)
        if (pipeSupported) {
            startWithVad(ordered, language, biasingStrings, result)
        } else {
            NanoSpeechServiceRunner.startWithService(
                context = context,
                mainHandler = mainHandler,
                services = ordered,
                index = 0,
                language = language,
                biasing = biasingStrings,
                isStillActive = { pendingResult === result },
                hasWorkingService = { lastWorkingService != null },
                onRecognizerCreated = { recognizer = it },
                onRecognizerReleased = ::releaseRecognizer,
                onWorkingService = { lastWorkingService = it },
                onPartial = { emitEventIfActive(result, it) },
                onFinalSuccess = { finishSuccess(result, it) },
                onFinalError = { code, message -> finishError(result, code, message) },
            )
        }
    }

    private fun startWithVad(
        ordered: List<ComponentName?>,
        language: String,
        biasingStrings: List<String>,
        result: MethodChannel.Result,
    ) {
        val vad = NanoContinuousVadCapture().also { activeVad = it }
        val preferredService = ordered.firstOrNull { it != null }
        NanoAudioPipeTranscriber.runVadTurn(
            vadExecutor, context, mainHandler, vad, preferredService, language, biasingStrings,
            onRms = { rms -> emitEventIfActive(result, rms) },
            onSpeechStarted = { emitEventIfActive(result, mapOf("status" to "speech_started")) },
            onPartial = { partial -> emitEventIfActive(result, partial) },
        ) { pipeRes ->
            if (activeVad === vad) activeVad = null
            if (pendingResult !== result) return@runVadTurn
            when {
                pipeRes == null -> finishSuccess(result, null)
                pipeRes.unsupported -> {
                    pipeSupported = false
                    lastUntranscribedPcm = pipeRes.pcm16k
                    finishSuccess(result, null)
                }
                else -> {
                    pipeRes.text?.takeIf { it.isNotBlank() }?.let { partialSinkProvider()?.success(it) }
                    finishSuccess(result, pipeRes.text?.takeIf { it.isNotBlank() })
                }
            }
        }
    }

    /** Cierra la grabación actual procesando y transcribiendo lo que el usuario ya dijo. */
    fun finishListening() {
        activeVad?.stopAndFlush()
        runCatching { recognizer?.stopListening() }
    }

    /** Aborta y descarta cualquier captura en curso liberando el micrófono de inmediato. */
    fun cancelRecognition() {
        activeVad?.cancel()
        activeVad = null
        runCatching { recognizer?.cancel(); recognizer?.destroy() }
        recognizer = null
        pendingResult?.success(null)
        pendingResult = null
    }

    /** Cierre definitivo al destruir el canal de la Activity (cero hilos zombi). */
    fun close() {
        activeVad?.cancel()
        activeVad = null
        lastUntranscribedPcm = null
        pendingResult?.error("activity_destroyed", "Pantalla cerrada", null)
        pendingResult = null
        runCatching { recognizer?.destroy() }
        recognizer = null
        vadExecutor.shutdownNow()
    }

    private fun releaseRecognizer(rec: SpeechRecognizer) {
        runCatching { rec.destroy() }
        if (recognizer === rec) recognizer = null
    }

    private fun emitEventIfActive(result: MethodChannel.Result, payload: Any) {
        mainHandler.post { if (pendingResult === result) partialSinkProvider()?.success(payload) }
    }

    private fun finishSuccess(result: MethodChannel.Result, text: String?) {
        if (pendingResult !== result) return
        pendingResult = null
        result.success(text)
    }

    private fun finishError(result: MethodChannel.Result, code: String, message: String) {
        if (pendingResult !== result) return
        pendingResult = null
        result.error(code, message, null)
    }
}
