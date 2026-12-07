package dev.nanoai.mobile.channels

import android.annotation.SuppressLint
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.util.Log
import java.io.ByteArrayOutputStream
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Captura continua de voz por hardware con VAD (Voice Activity Detection) adaptativo.
 *
 * QUÉ HACE:
 * Escucha el micrófono en PCM 16kHz mono con pre-roll de 600ms, capturando desde un saludo
 * breve ("Hola", "Sí") hasta párrafos extensos de 60s sin cortes prematuros.
 *
 * CÓMO FUNCIONA:
 * 1. Mantiene una ventana circular `preRoll` de 600ms para conservar la primera consonante.
 * 2. Acota la calibración de `noiseFloor` para que un clic inicial o eco jamás ensordezca el VAD.
 * 3. Distingue `stopAndFlush()` (el usuario pulsó Detener para transcribir lo dicho) de `cancel()`.
 *
 * POR QUÉ EXISTE:
 * Evita que Google STT corte al usuario a mitad de una idea o descarte audio al detener dictado.
 */
internal class NanoContinuousVadCapture(
    private val manualDictation: Boolean = false,
) {
    companion object {
        private const val TAG = "NanoVad"
        private const val SAMPLE_RATE = 16000
        private const val FRAME_BYTES = 640 // 20 ms de audio PCM 16-bit mono a 16 kHz
        private const val PRE_ROLL_FRAMES = 30 // 600 ms previos para no recortar inicio de palabra
        private const val SPEECH_START_FRAMES = 3 // 60 ms bastan para detectar "Hola" o "Sí"
        private const val SHORT_SILENCE_FRAMES = 65 // ~1.30 s de silencio final en frases cortas
        private const val PARAGRAPH_SILENCE_FRAMES = 125 // ~2.50 s al dictar ideas/párrafos
        private const val MANUAL_SILENCE_FRAMES = 225 // ~4.50 s en dictado manual del compositor
        private const val PARAGRAPH_VOICED_FRAMES = 90 // 1.8 s de voz real activan modo párrafo
        private const val MAX_TOTAL_FRAMES = 3200 // Hasta 64 s continuos por segmento
        private const val IDLE_TIMEOUT_FRAMES = 650 // 13 s esperando voz inicial
    }

    private val cancelled = AtomicBoolean(false)
    private val stoppedEarly = AtomicBoolean(false)

    /** Cancela y descarta el audio (solo al cerrar pantalla o abortar sesión). */
    fun cancel() {
        cancelled.set(true)
    }

    /** Finaliza la grabación de inmediato conservando todo el audio hablado para transcribirlo. */
    fun stopAndFlush() {
        stoppedEarly.set(true)
    }

    /** Captura una intervención completa y devuelve sus bytes PCM 16kHz (`null` si hubo silencio). */
    fun captureUtterance(
        onRms: (Double) -> Unit,
        onSpeechStarted: () -> Unit,
    ): ByteArray? {
        val record = createAudioRecord() ?: return null
        var effects: NanoLiveAudioSupport.Effects? = null
        val preRoll = ArrayDeque<ByteArray>(PRE_ROLL_FRAMES)
        val out = ByteArrayOutputStream()
        var speaking = false
        var noiseFloor = 0.014
        var speechFrames = 0
        var silenceFrames = 0
        var voicedFrames = 0
        var totalFrames = 0
        var idleFrames = 0
        var tick = 0

        try {
            effects = NanoLiveAudioSupport.attachEffects(record.audioSessionId)
            record.startRecording()
            val buf = ByteArray(FRAME_BYTES)

            while (!cancelled.get() && !stoppedEarly.get()) {
                val read = record.read(buf, 0, FRAME_BYTES)
                if (read <= 0) {
                    if (read < 0) break
                    continue
                }
                val rms = NanoLiveAudioSupport.normalizedRms(buf, read)
                if (tick++ % 2 == 0) onRms(rms)

                if (!speaking) {
                    if (preRoll.size >= PRE_ROLL_FRAMES) preRoll.removeFirst()
                    preRoll.addLast(buf.copyOf(read))
                    val startThresh = maxOf(0.034, noiseFloor * 2.0)
                    if (rms >= startThresh) {
                        if (++speechFrames >= SPEECH_START_FRAMES) {
                            speaking = true
                            for (frame in preRoll) out.write(frame)
                            preRoll.clear()
                            voicedFrames = speechFrames
                            onSpeechStarted()
                        }
                    } else {
                        speechFrames = 0
                        val clampedRms = rms.coerceAtMost(0.040)
                        noiseFloor = (noiseFloor * 0.92 + clampedRms * 0.08).coerceIn(0.008, 0.028)
                    }
                    if (!speaking && ++idleFrames >= IDLE_TIMEOUT_FRAMES) break
                } else {
                    out.write(buf, 0, read)
                    totalFrames++
                    val keepThresh = maxOf(0.025, noiseFloor * 1.5)
                    if (rms >= keepThresh) {
                        silenceFrames = 0
                        voicedFrames++
                    } else {
                        silenceFrames++
                    }
                    val allowedSilence = when {
                        manualDictation -> MANUAL_SILENCE_FRAMES
                        voicedFrames >= PARAGRAPH_VOICED_FRAMES -> PARAGRAPH_SILENCE_FRAMES
                        else -> SHORT_SILENCE_FRAMES
                    }
                    if (silenceFrames >= allowedSilence || totalFrames >= MAX_TOTAL_FRAMES) break
                }
            }
            if (!speaking && stoppedEarly.get() && preRoll.isNotEmpty()) {
                for (frame in preRoll) out.write(frame)
                speaking = voicedFrames > 0 || out.size() >= FRAME_BYTES * 8
            }
        } catch (e: Throwable) {
            Log.w(TAG, "capture error: ${e.message}")
            return null
        } finally {
            onRms(0.0)
            runCatching {
                if (record.recordingState == AudioRecord.RECORDSTATE_RECORDING) record.stop()
            }
            runCatching { record.release() }
            effects?.release()
        }

        val valid = speaking && !cancelled.get() && out.size() >= FRAME_BYTES * 5
        return if (valid) out.toByteArray() else null
    }

    /** Inicializa AudioRecord probando fuentes optimizadas para reconocimiento de voz. */
    @SuppressLint("MissingPermission")
    private fun createAudioRecord(): AudioRecord? {
        val minBuf = AudioRecord.getMinBufferSize(
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
        ).coerceAtLeast(FRAME_BYTES * 8)
        for (source in intArrayOf(
            MediaRecorder.AudioSource.VOICE_RECOGNITION,
            MediaRecorder.AudioSource.VOICE_COMMUNICATION,
        )) {
            val rec = runCatching {
                AudioRecord(source, SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, minBuf)
            }.getOrNull()
            if (rec != null && rec.state == AudioRecord.STATE_INITIALIZED) return rec
            runCatching { rec?.release() }
        }
        Log.w(TAG, "AudioRecord no pudo inicializarse")
        return null
    }
}
