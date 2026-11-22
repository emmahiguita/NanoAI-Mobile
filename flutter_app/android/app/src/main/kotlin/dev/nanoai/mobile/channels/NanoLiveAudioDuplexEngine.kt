package dev.nanoai.mobile.channels

import android.annotation.SuppressLint
import android.content.Context
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.AudioTrack
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import dev.nanoai.mobile.services.NanoVoiceForegroundService
import io.flutter.plugin.common.EventChannel
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Motor de audio PCM full-duplex para streaming de voz bidireccional.
 *
 * QUÉ HACE: captura micrófono PCM 16kHz en paralelo con reproducción PCM 24kHz.
 * CÓMO FUNCIONA: activa AEC/NS hardware, AudioFocus y cola de salida asíncrona.
 * POR QUÉ: evita bloqueos en Main Thread y permite barge-in en <20ms.
 */
internal class NanoLiveAudioDuplexEngine(
    private val context: Context,
    private val micSinkProvider: () -> EventChannel.EventSink?,
) {
    private val main = Handler(Looper.getMainLooper())
    private val running = AtomicBoolean(false)
    private val trackLock = Any()
    // Capacidad ampliada (256 chunks ≈ 5.1 s @ 20 ms) para evitar descartes en TTS rápido.
    private val playbackQueue = LinkedBlockingQueue<ByteArray>(256)
    private var recorder: AudioRecord? = null
    private var track: AudioTrack? = null
    private var effects: NanoLiveAudioSupport.Effects? = null
    private var captureThread: Thread? = null
    private var playbackThread: Thread? = null
    private var focusRequest: AudioFocusRequest? = null
    private var previousAudioMode = AudioManager.MODE_NORMAL

    val isRunning: Boolean get() = running.get()

    @SuppressLint("MissingPermission")
    fun start(captureMic: Boolean = true): Boolean {
        if (running.get()) return true
        val audioManager = context.getSystemService(AudioManager::class.java)
        previousAudioMode = audioManager?.mode ?: AudioManager.MODE_NORMAL
        focusRequest = NanoLiveAudioSupport.requestVoiceFocus(audioManager)
        audioManager?.mode = AudioManager.MODE_IN_COMMUNICATION
        NanoLiveAudioSupport.routeSpeakerIfNoHeadset(audioManager)

        var rec: AudioRecord? = null
        var attached: NanoLiveAudioSupport.Effects? = null
        if (captureMic) {
            val minRec = AudioRecord.getMinBufferSize(
                NanoLiveAudioSupport.MIC_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
            ).coerceAtLeast(NanoLiveAudioSupport.FRAME_BYTES * 4)

            val created = AudioRecord(
                MediaRecorder.AudioSource.VOICE_COMMUNICATION,
                NanoLiveAudioSupport.MIC_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                minRec,
            )
            if (created.state != AudioRecord.STATE_INITIALIZED) {
                created.release()
                restoreAudioManager(audioManager)
                return false
            }
            rec = created
            attached = NanoLiveAudioSupport.attachEffects(created.audioSessionId)
        }

        val outTrack = NanoLiveAudioSupport.buildOutputTrack()
        if (outTrack.state != AudioTrack.STATE_INITIALIZED) {
            outTrack.release()
            attached?.release()
            rec?.release()
            restoreAudioManager(audioManager)
            return false
        }

        effects = attached
        recorder = rec
        synchronized(trackLock) { track = outTrack }
        playbackQueue.clear()
        running.set(true)
        outTrack.play()
        if (rec != null) {
            NanoVoiceForegroundService.start(context)
            rec.startRecording()
            captureThread = Thread({ captureLoop(rec) }, "NanoLiveMic").apply { start() }
        }
        playbackThread = Thread({ playbackLoop() }, "NanoLiveOut").apply { start() }
        return true
    }

    /** Encola el chunk PCM sin bloquear el hilo principal de Flutter/Android. */
    fun writePcm(pcm: ByteArray): Boolean {
        if (!running.get() || pcm.isEmpty()) return false
        return playbackQueue.offer(pcm.copyOf())
    }

    /** Descarta cola y buffer de salida en <20ms al detectar interrupción. */
    fun flushOutput() {
        playbackQueue.clear()
        synchronized(trackLock) {
            val active = track ?: return
            runCatching {
                active.pause()
                active.flush()
                if (running.get()) active.play()
            }
        }
    }

    fun stop() {
        if (!running.getAndSet(false)) return
        playbackQueue.clear()
        val cap = captureThread.also { captureThread = null }
        val play = playbackThread.also { playbackThread = null }
        val rec = recorder.also { recorder = null }
        val fx = effects.also { effects = null }
        val focus = focusRequest.also { focusRequest = null }
        val prevMode = previousAudioMode

        val cleanup = Runnable {
            runCatching { rec?.stop() }
            runCatching { cap?.join(250) }
            runCatching { play?.join(250) }
            runCatching { fx?.release() }
            runCatching { rec?.release() }
            synchronized(trackLock) {
                runCatching {
                    track?.pause()
                    track?.flush()
                    track?.stop()
                    track?.release()
                }
                track = null
            }
            val audioManager = context.getSystemService(AudioManager::class.java)
            restoreAudioManager(audioManager, prevMode, focus)
            NanoVoiceForegroundService.stop(context)
        }
        // Evita bloquear Main Thread hasta 500 ms con join() durante cierres rápidos.
        if (Looper.myLooper() == Looper.getMainLooper()) {
            Thread(cleanup, "NanoLiveStop").apply { isDaemon = true; start() }
        } else {
            cleanup.run()
        }
    }

    private fun restoreAudioManager(
        audioManager: AudioManager?,
        mode: Int = previousAudioMode,
        focus: AudioFocusRequest? = focusRequest,
    ) {
        NanoLiveAudioSupport.clearCommunicationRouting(audioManager)
        audioManager?.mode = mode
        NanoLiveAudioSupport.abandonVoiceFocus(audioManager, focus)
        if (focus === focusRequest) focusRequest = null
    }

    private fun playbackLoop() {
        while (running.get()) {
            val chunk = playbackQueue.poll(60, TimeUnit.MILLISECONDS) ?: continue
            synchronized(trackLock) {
                val active = track ?: return
                if (active.playState != AudioTrack.PLAYSTATE_PLAYING) active.play()
                var offset = 0
                while (offset < chunk.size && running.get()) {
                    val written = active.write(chunk, offset, chunk.size - offset, AudioTrack.WRITE_BLOCKING)
                    if (written <= 0) break
                    offset += written
                }
            }
        }
    }

    private fun captureLoop(rec: AudioRecord) {
        val buffer = ByteArray(NanoLiveAudioSupport.FRAME_BYTES)
        while (running.get()) {
            val read = rec.read(buffer, 0, buffer.size)
            if (read <= 0) continue
            val frame = if (read == buffer.size) buffer.copyOf() else buffer.copyOf(read)
            val rms = NanoLiveAudioSupport.normalizedRms(frame, read)
            main.post {
                if (!running.get()) return@post
                micSinkProvider()?.success(mapOf("pcm" to frame, "rms" to rms))
            }
        }
    }
}
