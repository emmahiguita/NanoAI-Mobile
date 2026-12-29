package dev.nanoai.mobile.audio

import android.content.Context
import android.net.Uri
import android.os.Handler
import androidx.annotation.OptIn
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.offline.DownloadRequest
import androidx.media3.exoplayer.offline.DownloadService
import androidx.media3.exoplayer.scheduler.Requirements
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * QUÉ HACE:
 * Expone el motor nativo Media3 (`ExoPlayer` audio puro + foco de audio + velocidad + escáner
 * `Music/NanoAI` + extracción de carátulas en hilo secundario) hacia Flutter.
 *
 * CÓMO FUNCIONA:
 * - Inicializa `ExoPlayer` diferido con `AudioAttributes` (`USAGE_MEDIA`, foco activo) y pausa al
 *   desconectar audífonos. Ejecuta `listLocalAudio` y `extractArtwork` fuera del hilo principal.
 * - Emite estado + posición cada `500 ms` solo mientras reproduce y notifica errores reales.
 *
 * POR QUÉ EXISTE:
 * Ofrece reproducción fluida sin competir con `AudioService` ni bloquear UI (< 199L, SRP).
 */
@OptIn(UnstableApi::class)
internal class NanoAudioCoreChannel(
    private val context: Context,
    private val mainHandler: Handler,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private val ioExecutor = Executors.newSingleThreadExecutor { r -> Thread(r, "nano-audio-io").apply { isDaemon = true } }
    private var player: ExoPlayer? = null
    private var eventSink: EventChannel.EventSink? = null
    private var maxAudioBitrateBps: Int = BITRATE_BALANCED
    private var playbackSpeed: Float = 1.0f
    private var lastError: String? = null
    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private val positionTicker = object : Runnable {
        override fun run() {
            val p = player ?: return
            if (eventSink == null || !p.isPlaying) return
            emitState(); mainHandler.postDelayed(this, TICK_MS)
        }
    }
    private val playerListener = object : Player.Listener {
        override fun onPlaybackStateChanged(playbackState: Int) { emitState(); syncTicker() }
        override fun onIsPlayingChanged(isPlaying: Boolean) { emitState(); syncTicker() }
        override fun onPlayerError(error: PlaybackException) {
            lastError = error.errorCodeName.ifBlank { error.message ?: "Error de reproducción" }; emitState()
        }
    }

    fun register(messenger: BinaryMessenger) {
        methodChannel = MethodChannel(messenger, METHOD_CHANNEL).also { it.setMethodCallHandler(this) }
        eventChannel = EventChannel(messenger, EVENT_CHANNEL).also { it.setStreamHandler(this) }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) { eventSink = events; emitState(); syncTicker() }
    override fun onCancel(arguments: Any?) { eventSink = null; mainHandler.removeCallbacks(positionTicker) }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "play" -> handlePlay(call, result)
            "pause" -> { player?.pause(); result.success(stateMap()) }
            "resume" -> { lastError = null; player?.play(); result.success(stateMap()) }
            "stop" -> { lastError = null; player?.stop(); result.success(stateMap()) }
            "seek" -> { player?.seekTo((call.argument<Number>("positionMs")?.toLong() ?: 0L).coerceAtLeast(0L)); result.success(stateMap()) }
            "setSpeed" -> {
                playbackSpeed = (call.argument<Number>("speed")?.toFloat() ?: 1.0f).coerceIn(0.5f, 2.5f)
                player?.setPlaybackSpeed(playbackSpeed); emitState(); result.success(mapOf("speed" to playbackSpeed))
            }
            "setDataMode" -> {
                val mode = call.argument<String>("mode") ?: "balanced"
                maxAudioBitrateBps = bitrateForMode(mode); player?.let(::applyTrackPolicy)
                result.success(mapOf("mode" to mode, "maxAudioBitrateBps" to maxAudioBitrateBps))
            }
            "download" -> {
                val id = call.argument<String>("id")?.trim().orEmpty(); val url = call.argument<String>("url")?.trim().orEmpty()
                if (id.isEmpty() || !NanoAudioCacheStore.isAuthorizedUri(url)) { result.error("INVALID_DOWNLOAD", "ID vacío o fuente no autorizada", null); return }
                DownloadService.sendAddDownload(context, NanoAudioDownloadService::class.java, DownloadRequest.Builder(id, Uri.parse(url)).build(), false)
                result.success(true)
            }
            "removeDownload" -> {
                call.argument<String>("id")?.trim()?.takeIf { it.isNotEmpty() }?.let { DownloadService.sendRemoveDownload(context, NanoAudioDownloadService::class.java, it, false) }
                result.success(true)
            }
            "setWifiOnly" -> {
                val wifiOnly = call.argument<Boolean>("wifiOnly") ?: false
                NanoAudioCacheStore.downloadManager(context).requirements = Requirements(if (wifiOnly) Requirements.NETWORK_UNMETERED else Requirements.NETWORK)
                result.success(wifiOnly)
            }
            "listDownloads" -> result.success(NanoAudioCacheStore.listDownloads(context))
            "listLocalAudio" -> ioExecutor.execute {
                val items = runCatching { NanoLocalAudioScanner.listNanoAudio(context) }.getOrDefault(emptyList())
                mainHandler.post { runCatching { result.success(items) } }
            }
            "extractArtwork" -> {
                val rawUri = call.argument<String>("uri")?.trim().orEmpty()
                ioExecutor.execute {
                    val path = runCatching { NanoLocalAudioScanner.extractAndCacheArtwork(context, rawUri) }.getOrNull()
                    mainHandler.post { runCatching { result.success(path) } }
                }
            }
            "getState" -> result.success(stateMap())
            else -> result.notImplemented()
        }
    }

    private fun handlePlay(call: MethodCall, result: MethodChannel.Result) {
        val url = call.argument<String>("url")?.trim().orEmpty()
        if (!NanoAudioCacheStore.isAuthorizedUri(url)) { result.error("UNAUTHORIZED_SOURCE", "Solo fuentes locales o directas autorizadas", null); return }
        call.argument<Int>("maxBitrateBps")?.takeIf { it in 16_000..320_000 }?.let { maxAudioBitrateBps = it }
        lastError = null
        val p = ensurePlayer()
        applyTrackPolicy(p); p.setPlaybackSpeed(playbackSpeed)
        p.setMediaItem(MediaItem.fromUri(url)); p.prepare(); p.play()
        result.success(stateMap())
    }

    private fun ensurePlayer(): ExoPlayer = player ?: ExoPlayer.Builder(context.applicationContext)
        .setMediaSourceFactory(DefaultMediaSourceFactory(NanoAudioCacheStore.playbackDataSourceFactory(context)))
        .setAudioAttributes(AudioAttributes.Builder().setContentType(C.AUDIO_CONTENT_TYPE_MUSIC).setUsage(C.USAGE_MEDIA).build(), true)
        .setHandleAudioBecomingNoisy(true)
        .build().also { p -> applyTrackPolicy(p); p.addListener(playerListener); player = p }

    private fun applyTrackPolicy(p: ExoPlayer) {
        p.trackSelectionParameters = p.trackSelectionParameters.buildUpon()
            .setMaxAudioBitrate(maxAudioBitrateBps).setTrackTypeDisabled(C.TRACK_TYPE_VIDEO, true).build()
    }

    private fun syncTicker() {
        mainHandler.removeCallbacks(positionTicker)
        if (eventSink != null && player?.isPlaying == true) mainHandler.postDelayed(positionTicker, TICK_MS)
    }

    private fun stateMap(): Map<String, Any> {
        val p = player; val ps = p?.playbackState ?: Player.STATE_IDLE
        val label = when (ps) { Player.STATE_BUFFERING -> "buffering"; Player.STATE_READY -> "ready"; Player.STATE_ENDED -> "ended"; else -> "idle" }
        return buildMap {
            put("playing", p?.isPlaying == true); put("positionMs", p?.currentPosition ?: 0L)
            put("durationMs", p?.duration?.takeIf { it > 0L } ?: 0L); put("maxAudioBitrateBps", maxAudioBitrateBps)
            put("playbackState", ps); put("state", label); put("speed", playbackSpeed.toDouble())
            lastError?.let { put("error", it) }
        }
    }

    private fun emitState() {
        val sink = eventSink ?: return; val snapshot = stateMap()
        mainHandler.post { runCatching { sink.success(snapshot) } }
    }

    fun close() {
        mainHandler.removeCallbacks(positionTicker); ioExecutor.shutdownNow()
        methodChannel?.setMethodCallHandler(null); methodChannel = null
        eventChannel?.setStreamHandler(null); eventChannel = null
        eventSink = null; player?.removeListener(playerListener); player?.release(); player = null
    }

    companion object {
        const val METHOD_CHANNEL = "dev.nanoai.mobile/audio_core"
        const val EVENT_CHANNEL = "dev.nanoai.mobile/audio_core_events"
        private const val TICK_MS = 500L
        private const val BITRATE_BALANCED = 64_000
        private fun bitrateForMode(mode: String): Int = when (mode.lowercase()) {
            "ultra_saver" -> 24_000; "saver" -> 48_000; "high" -> 96_000; else -> BITRATE_BALANCED
        }
    }
}
