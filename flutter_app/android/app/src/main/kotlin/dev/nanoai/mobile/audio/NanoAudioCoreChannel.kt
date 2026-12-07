package dev.nanoai.mobile.audio

import android.content.Context
import android.net.Uri
import android.os.Handler
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.MediaItem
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

/**
 * QUÉ HACE:
 * Expone el motor nativo Media3 (`ExoPlayer` audio puro 24–96 kbps + caché LRU + `DownloadManager`
 * offline Wi-Fi-only) hacia Flutter mediante `MethodChannel` y `EventChannel`.
 *
 * CÓMO FUNCIONA:
 * - Inicializa `ExoPlayer` de forma diferida (0 RAM si no se usa) deshabilitando `C.TRACK_TYPE_VIDEO`
 *   y aplicando `setMaxAudioBitrate` según el modo (`ultra_saver`, `saver`, `balanced`, `high`).
 * - Valida cada URI con `NanoAudioCacheStore.isAuthorizedUri` para nunca procesar streams de YouTube.
 *
 * POR QUÉ EXISTE:
 * Ofrece reproducción de audio puro y biblioteca offline real sin competir con `AudioService` (< 199 líneas).
 */
@OptIn(UnstableApi::class)
internal class NanoAudioCoreChannel(
    private val context: Context,
    private val mainHandler: Handler,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private var player: ExoPlayer? = null
    private var eventSink: EventChannel.EventSink? = null
    private var maxAudioBitrateBps: Int = BITRATE_BALANCED
    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null

    private val playerListener = object : Player.Listener {
        override fun onPlaybackStateChanged(playbackState: Int) = emitState()
        override fun onIsPlayingChanged(isPlaying: Boolean) = emitState()
    }

    fun register(messenger: BinaryMessenger) {
        methodChannel = MethodChannel(messenger, METHOD_CHANNEL).also { it.setMethodCallHandler(this) }
        eventChannel = EventChannel(messenger, EVENT_CHANNEL).also { it.setStreamHandler(this) }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        emitState()
    }

    override fun onCancel(arguments: Any?) { eventSink = null }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "play" -> {
                val url = call.argument<String>("url")?.trim().orEmpty()
                if (!NanoAudioCacheStore.isAuthorizedUri(url)) {
                    result.error("UNAUTHORIZED_SOURCE", "Solo fuentes locales o directas autorizadas", null)
                    return
                }
                val bps = call.argument<Int>("maxBitrateBps")
                if (bps != null && bps in 16_000..320_000) maxAudioBitrateBps = bps
                val p = ensurePlayer()
                applyTrackPolicy(p)
                p.setMediaItem(MediaItem.fromUri(url))
                p.prepare()
                p.play()
                result.success(stateMap())
            }
            "pause" -> { player?.pause(); result.success(stateMap()) }
            "resume" -> { player?.play(); result.success(stateMap()) }
            "stop" -> { player?.stop(); result.success(stateMap()) }
            "seek" -> {
                val ms = (call.argument<Number>("positionMs")?.toLong() ?: 0L).coerceAtLeast(0L)
                player?.seekTo(ms)
                result.success(stateMap())
            }
            "setDataMode" -> {
                val mode = call.argument<String>("mode") ?: "balanced"
                maxAudioBitrateBps = bitrateForMode(mode)
                player?.let(::applyTrackPolicy)
                result.success(mapOf("mode" to mode, "maxAudioBitrateBps" to maxAudioBitrateBps))
            }
            "download" -> {
                val id = call.argument<String>("id")?.trim().orEmpty()
                val url = call.argument<String>("url")?.trim().orEmpty()
                if (id.isEmpty() || !NanoAudioCacheStore.isAuthorizedUri(url)) {
                    result.error("INVALID_DOWNLOAD", "ID vacío o fuente no autorizada", null)
                    return
                }
                val req = DownloadRequest.Builder(id, Uri.parse(url)).build()
                DownloadService.sendAddDownload(context, NanoAudioDownloadService::class.java, req, false)
                result.success(true)
            }
            "removeDownload" -> {
                val id = call.argument<String>("id")?.trim().orEmpty()
                if (id.isNotEmpty()) {
                    DownloadService.sendRemoveDownload(context, NanoAudioDownloadService::class.java, id, false)
                }
                result.success(true)
            }
            "setWifiOnly" -> {
                val wifiOnly = call.argument<Boolean>("wifiOnly") ?: true
                val reqs = if (wifiOnly) Requirements(Requirements.NETWORK_UNMETERED) else Requirements(Requirements.NETWORK)
                NanoAudioCacheStore.downloadManager(context).requirements = reqs
                result.success(wifiOnly)
            }
            "listDownloads" -> result.success(NanoAudioCacheStore.listDownloads(context))
            "getState" -> result.success(stateMap())
            else -> result.notImplemented()
        }
    }

    private fun ensurePlayer(): ExoPlayer =
        player ?: ExoPlayer.Builder(context.applicationContext)
            .setMediaSourceFactory(DefaultMediaSourceFactory(NanoAudioCacheStore.playbackDataSourceFactory(context)))
            .build()
            .also { p ->
                applyTrackPolicy(p)
                p.addListener(playerListener)
                player = p
            }

    private fun applyTrackPolicy(p: ExoPlayer) {
        p.trackSelectionParameters = p.trackSelectionParameters
            .buildUpon()
            .setMaxAudioBitrate(maxAudioBitrateBps)
            .setTrackTypeDisabled(C.TRACK_TYPE_VIDEO, true)
            .build()
    }

    private fun stateMap(): Map<String, Any> {
        val p = player
        return mapOf(
            "playing" to (p?.isPlaying == true),
            "positionMs" to (p?.currentPosition ?: 0L),
            "durationMs" to (p?.duration?.takeIf { it > 0L } ?: 0L),
            "maxAudioBitrateBps" to maxAudioBitrateBps,
            "playbackState" to (p?.playbackState ?: Player.STATE_IDLE),
        )
    }

    private fun emitState() {
        val sink = eventSink ?: return
        val snapshot = stateMap()
        mainHandler.post { runCatching { sink.success(snapshot) } }
    }

    fun close() {
        methodChannel?.setMethodCallHandler(null); methodChannel = null
        eventChannel?.setStreamHandler(null); eventChannel = null
        eventSink = null
        player?.removeListener(playerListener)
        player?.release()
        player = null
    }

    companion object {
        const val METHOD_CHANNEL = "dev.nanoai.mobile/audio_core"
        const val EVENT_CHANNEL = "dev.nanoai.mobile/audio_core_events"
        private const val BITRATE_ULTRA_SAVER = 24_000
        private const val BITRATE_SAVER = 48_000
        private const val BITRATE_BALANCED = 64_000
        private const val BITRATE_HIGH = 96_000

        private fun bitrateForMode(mode: String): Int = when (mode.lowercase()) {
            "ultra_saver" -> BITRATE_ULTRA_SAVER
            "saver" -> BITRATE_SAVER
            "high" -> BITRATE_HIGH
            else -> BITRATE_BALANCED
        }
    }
}
