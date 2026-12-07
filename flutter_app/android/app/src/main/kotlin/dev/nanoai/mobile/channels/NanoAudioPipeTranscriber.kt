package dev.nanoai.mobile.channels

import android.content.ComponentName
import android.content.Context
import android.media.AudioFormat
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.ParcelFileDescriptor
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.util.Log
import java.util.concurrent.CountDownLatch
import java.util.concurrent.ExecutorService
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Transcriptor por pipe de audio (`EXTRA_AUDIO_SOURCE`) para Android 13+ sincronizado con `onReadyForSpeech`.
 *
 * QUÉ HACE:
 * Inyecta un bloque PCM 16kHz ya capturado por [NanoContinuousVadCapture] hacia un servicio STT
 * explícito (`GoogleTTSRecognitionService`, evitando `AiAi`) sin perder el buffer PCM original.
 *
 * CÓMO FUNCIONA:
 * 1. Espera hasta 450 ms a que `onReadyForSpeech` confirme enlace antes de volcar el PCM al pipe.
 * 2. Dosifica bloques de 100 ms cada 22 ms (~4.5x tiempo real) para no saturar ni cerrar EOF en frío.
 * 3. Devuelve siempre `pcm16k` dentro de [PipeResult] para que jamás se descarte voz ya hablada.
 *
 * POR QUÉ EXISTE:
 * Respalda entornos Android 13+ sin red ni Whisper local descargado aún (< 195 líneas).
 */
internal object NanoAudioPipeTranscriber {
    private const val TAG = "NanoVad"
    private const val CHUNK_BYTES = 3200 // 100 ms PCM16 @ 16kHz
    private const val SUBSTANTIAL_AUDIO_BYTES = 16000 // >= 0.5 s

    data class PipeResult(
        val text: String?,
        val unsupported: Boolean,
        val pcm16k: ByteArray,
    )

    /** Captura por VAD en background y transcribe el bloque resultante sobre [service]. */
    fun runVadTurn(
        executor: ExecutorService,
        context: Context,
        mainHandler: Handler,
        vad: NanoContinuousVadCapture,
        service: ComponentName?,
        language: String,
        biasingStrings: List<String>,
        onRms: (Double) -> Unit,
        onSpeechStarted: () -> Unit,
        onPartial: (String) -> Unit,
        onDone: (PipeResult?) -> Unit,
    ) {
        executor.execute {
            val pcm = vad.captureUtterance(onRms, onSpeechStarted)
            if (pcm == null) {
                mainHandler.post { onDone(null) }
            } else {
                transcribe(context, mainHandler, service, pcm, language, biasingStrings, onPartial) { res ->
                    mainHandler.post { onDone(res) }
                }
            }
        }
    }

    /** Envía `pcm16k` por un pipe POSIX al `SpeechRecognizer` seleccionado. */
    fun transcribe(
        context: Context,
        mainHandler: Handler,
        service: ComponentName?,
        pcm16k: ByteArray,
        language: String,
        biasingStrings: List<String>,
        onPartial: (String) -> Unit,
        onDone: (PipeResult) -> Unit,
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            onDone(PipeResult(null, unsupported = true, pcm16k = pcm16k))
            return
        }
        val pipe = runCatching { ParcelFileDescriptor.createPipe() }.getOrElse {
            onDone(PipeResult(null, unsupported = true, pcm16k = pcm16k))
            return
        }
        val readFd = pipe[0]
        val writeFd = pipe[1]
        val doneOnce = AtomicBoolean(false)
        val readyGate = CountDownLatch(1)
        var recognizer: SpeechRecognizer? = null
        var writerThread: Thread? = null

        val audioMs = (pcm16k.size * 1000L) / 32000L
        val timeoutMs = (audioMs + 12_000L).coerceIn(14_000L, 75_000L)

        fun finish(res: PipeResult) {
            if (!doneOnce.compareAndSet(false, true)) return
            readyGate.countDown()
            writerThread?.interrupt()
            writerThread = null
            runCatching { recognizer?.destroy() }
            recognizer = null
            runCatching { readFd.close() }
            runCatching { writeFd.close() }
            onDone(res)
        }

        val timeoutTask = Runnable {
            Log.w(TAG, "EXTRA_AUDIO_SOURCE timeout (${timeoutMs}ms)")
            finish(PipeResult(null, unsupported = true, pcm16k = pcm16k))
        }

        mainHandler.post {
            if (doneOnce.get()) return@post
            val intent = NanoSpeechNBestPicker.buildIntent(language, biasingStrings, 3200, 2200).apply {
                putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE, readFd)
                putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, 1)
                putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_ENCODING, AudioFormat.ENCODING_PCM_16BIT)
                putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_SAMPLING_RATE, 16000)
            }
            val rec = runCatching {
                if (service == null) SpeechRecognizer.createSpeechRecognizer(context)
                else SpeechRecognizer.createSpeechRecognizer(context, service)
            }.getOrElse {
                finish(PipeResult(null, unsupported = true, pcm16k = pcm16k))
                return@post
            }
            recognizer = rec
            var lastPartial = ""
            rec.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) = readyGate.countDown()
                override fun onResults(results: Bundle?) {
                    mainHandler.removeCallbacks(timeoutTask)
                    val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION).orEmpty()
                    val best = NanoSpeechNBestPicker.pickBest(matches, biasingStrings)
                        .takeIf { it.isNotBlank() } ?: lastPartial.ifBlank { null }
                    finish(PipeResult(best, unsupported = false, pcm16k = pcm16k))
                }
                override fun onPartialResults(partialResults: Bundle?) {
                    val partial = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        ?.firstOrNull()?.trim().orEmpty()
                    if (partial.isNotEmpty()) {
                        lastPartial = partial
                        onPartial(partial)
                    }
                }
                override fun onError(error: Int) {
                    mainHandler.removeCallbacks(timeoutTask)
                    if (lastPartial.isNotBlank()) {
                        finish(PipeResult(lastPartial, unsupported = false, pcm16k = pcm16k))
                        return
                    }
                    val broken = (error == SpeechRecognizer.ERROR_NO_MATCH && pcm16k.size >= SUBSTANTIAL_AUDIO_BYTES) ||
                        error != SpeechRecognizer.ERROR_SPEECH_TIMEOUT
                    finish(PipeResult(null, unsupported = broken, pcm16k = pcm16k))
                }
                override fun onBeginningOfSpeech() {}
                override fun onRmsChanged(rmsdB: Float) {}
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {}
                override fun onEvent(eventType: Int, params: Bundle?) {}
            })
            mainHandler.postDelayed(timeoutTask, timeoutMs)
            runCatching { rec.startListening(intent) }.onFailure {
                mainHandler.removeCallbacks(timeoutTask)
                finish(PipeResult(null, unsupported = true, pcm16k = pcm16k))
            }
        }

        writerThread = Thread({
            try {
                readyGate.await(450, TimeUnit.MILLISECONDS)
                ParcelFileDescriptor.AutoCloseOutputStream(writeFd).use { stream ->
                    var offset = 0
                    while (offset < pcm16k.size && !doneOnce.get() && !Thread.currentThread().isInterrupted) {
                        val len = minOf(CHUNK_BYTES, pcm16k.size - offset)
                        stream.write(pcm16k, offset, len)
                        offset += len
                        if (offset < pcm16k.size) Thread.sleep(22)
                    }
                    stream.flush()
                }
            } catch (_: Throwable) {}
        }, "NanoVadPipeWriter").also { it.start() }
    }
}
