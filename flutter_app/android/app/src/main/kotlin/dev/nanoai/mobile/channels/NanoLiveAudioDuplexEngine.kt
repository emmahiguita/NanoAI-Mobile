package dev.nanoai.mobile.channels

import android.content.Context
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.AudioRecord
import android.media.AudioTrack
import android.os.Handler
import android.os.Looper
import dev.nanoai.mobile.services.NanoVoiceForegroundService
import io.flutter.plugin.common.EventChannel
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Motor de audio PCM full-duplex con auto-recuperación ante llamadas, foco y Bluetooth.
 *
 * QUÉ HACE:
 * Captura micrófono PCM 16kHz en paralelo con reproducción PCM 24kHz sobreviviendo llamadas,
 * notas de voz externas y cambios dinámicos de ruta (Bluetooth/altavoz).
 *
 * CÓMO FUNCIONA:
 * Delega la creación de hardware en [NanoLiveAudioSupport] y la vigilancia del sistema en
 * [NanoAudioRouteMonitor]. Pausa durante `AUDIOFOCUS_LOSS_TRANSIENT` y reanuda en `AUDIOFOCUS_GAIN`.
 *
 * POR QUÉ EXISTE:
 * Evita sesiones mudas tras interrupciones y asegura barge-in en <20ms (< 195 líneas).
 */
internal class NanoLiveAudioDuplexEngine(
    private val context: Context,
    private val micSinkProvider: () -> EventChannel.EventSink?,
) {
    private val main = Handler(Looper.getMainLooper())
    private val running = AtomicBoolean(false)
    private val suspendedByFocus = AtomicBoolean(false)
    private val silencedBySystem = AtomicBoolean(false)
    private val trackLock = Any()
    private val playbackQueue = LinkedBlockingQueue<ByteArray>(512)

    private var recorder: AudioRecord? = null
    private var track: AudioTrack? = null
    private var effects: NanoLiveAudioSupport.Effects? = null
    private var routeMonitor: NanoAudioRouteMonitor? = null
    private var captureThread: Thread? = null
    private var playbackThread: Thread? = null
    private var focusRequest: AudioFocusRequest? = null
    private var previousAudioMode = AudioManager.MODE_NORMAL
    private var usedCommunicationMode = false
    private var ownsForegroundService = false

    val isRunning: Boolean get() = running.get()

    /** Abre captura/reproducción, solicita AudioFocus y activa el monitor de rutas y llamadas. */
    fun start(captureMic: Boolean = true): Boolean {
        if (running.get()) return true
        val audioManager = context.getSystemService(AudioManager::class.java)
        previousAudioMode = audioManager?.mode ?: AudioManager.MODE_NORMAL
        usedCommunicationMode = captureMic
        suspendedByFocus.set(false)
        silencedBySystem.set(false)
        focusRequest = NanoLiveAudioSupport.requestVoiceFocus(
            audioManager,
            exclusive = captureMic,
            onFocusChange = { change -> handleFocusChange(change, audioManager) },
        )
        if (captureMic) {
            audioManager?.mode = AudioManager.MODE_IN_COMMUNICATION
            NanoLiveAudioSupport.routeSpeakerIfNoHeadset(audioManager)
        }
        val rec = if (captureMic) NanoLiveAudioSupport.buildInputRecorder() else null
        if (captureMic && rec == null) {
            restoreAudioManager(audioManager); return false
        }
        val attached = rec?.let { NanoLiveAudioSupport.attachEffects(it.audioSessionId) }
        val outTrack = NanoLiveAudioSupport.buildOutputTrack(isCommunication = captureMic)
        if (outTrack.state != AudioTrack.STATE_INITIALIZED) {
            outTrack.release(); attached?.release(); rec?.release()
            restoreAudioManager(audioManager); return false
        }
        effects = attached; recorder = rec
        synchronized(trackLock) { track = outTrack }
        playbackQueue.clear(); running.set(true); outTrack.play()
        if (rec != null) {
            NanoVoiceForegroundService.start(context); ownsForegroundService = true
            routeMonitor = NanoAudioRouteMonitor(
                audioManager,
                onSilencedChanged = { silencedBySystem.set(it) },
                onRouteChanged = {
                    if (running.get() && usedCommunicationMode) {
                        NanoLiveAudioSupport.routeSpeakerIfNoHeadset(audioManager)
                    }
                },
            ).also { it.start(rec.audioSessionId) }
            rec.startRecording()
            captureThread = Thread({ captureLoop(rec) }, "NanoLiveMic").apply { start() }
        }
        playbackThread = Thread({ playbackLoop() }, "NanoLiveOut").apply { start() }
        return true
    }

    fun writePcm(pcm: ByteArray): Boolean =
        running.get() && pcm.isNotEmpty() && playbackQueue.offer(pcm.copyOf())

    /** Descarta cola y buffer de salida en <20ms al detectar interrupción (barge-in). */
    fun flushOutput() {
        playbackQueue.clear()
        synchronized(trackLock) {
            val active = track ?: return
            runCatching {
                active.pause(); active.flush()
                if (running.get() && !suspendedByFocus.get()) active.play()
            }
        }
    }

    /** Libera determinísticamente hilos, callbacks, hardware y ForegroundService. */
    fun stop() {
        if (!running.getAndSet(false)) return
        suspendedByFocus.set(false); silencedBySystem.set(false); playbackQueue.clear()
        routeMonitor?.stop(); routeMonitor = null
        runCatching { recorder?.stop() }
        captureThread?.join(250); captureThread = null
        playbackThread?.join(250); playbackThread = null
        effects?.release(); effects = null
        runCatching { recorder?.release() }; recorder = null
        synchronized(trackLock) {
            runCatching { track?.pause(); track?.flush(); track?.stop(); track?.release() }
            track = null
        }
        restoreAudioManager(context.getSystemService(AudioManager::class.java))
        if (ownsForegroundService) {
            ownsForegroundService = false
            NanoVoiceForegroundService.stop(context)
        }
    }

    private fun handleFocusChange(change: Int, audioManager: AudioManager?) {
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT,
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK,
            AudioManager.AUDIOFOCUS_LOSS -> {
                suspendedByFocus.set(true); flushOutput()
            }
            AudioManager.AUDIOFOCUS_GAIN -> {
                if (suspendedByFocus.getAndSet(false) && running.get()) {
                    if (usedCommunicationMode) {
                        audioManager?.mode = AudioManager.MODE_IN_COMMUNICATION
                        NanoLiveAudioSupport.routeSpeakerIfNoHeadset(audioManager)
                    }
                    synchronized(trackLock) { runCatching { track?.play() } }
                }
            }
        }
    }

    private fun restoreAudioManager(audioManager: AudioManager?) {
        if (usedCommunicationMode) {
            NanoLiveAudioSupport.clearCommunicationRouting(audioManager)
            audioManager?.mode = previousAudioMode
            usedCommunicationMode = false
        }
        NanoLiveAudioSupport.abandonVoiceFocus(audioManager, focusRequest)
        focusRequest = null
    }

    private fun playbackLoop() {
        while (running.get()) {
            val chunk = playbackQueue.poll(60, TimeUnit.MILLISECONDS) ?: continue
            if (suspendedByFocus.get()) continue
            synchronized(trackLock) {
                val active = track ?: return
                if (active.playState != AudioTrack.PLAYSTATE_PLAYING) active.play()
                var offset = 0
                while (offset < chunk.size && running.get() && !suspendedByFocus.get()) {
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
            if (read <= 0 || suspendedByFocus.get() || silencedBySystem.get()) continue
            val frame = if (read == buffer.size) buffer.copyOf() else buffer.copyOf(read)
            val rms = NanoLiveAudioSupport.normalizedRms(frame, read)
            main.post { if (running.get()) micSinkProvider()?.success(mapOf("pcm" to frame, "rms" to rms)) }
        }
    }
}
