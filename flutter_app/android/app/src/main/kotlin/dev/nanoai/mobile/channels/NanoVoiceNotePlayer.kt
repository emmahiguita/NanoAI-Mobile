package dev.nanoai.mobile.channels

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaMetadataRetriever
import android.media.MediaPlayer
import android.media.PlaybackParams
import android.net.Uri
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Reproductor nativo de notas de voz con AudioFocus, velocidad real (`PlaybackParams`) y seek.
 *
 * QUÉ HACE:
 * Administra un único [MediaPlayer] compartido para reproducir, pausar, reanudar, saltar (`seekTo`)
 * y cambiar la velocidad real (0.5x–2.5x) de archivos locales sin desincronizar la barra de progreso.
 *
 * POR QUÉ EXISTE:
 * Antes `NanoVoiceNoteRecorder` carecía de `AudioFocus`, no soportaba pausa/reanudación ni `seekTo`,
 * y la velocidad 1.5x/2.0x solo aceleraba un `Timer` en Flutter sin cambiar el audio real.
 *
 * ADMINISTRACIÓN DE RECURSOS:
 * Garantiza `mmr.release()` en bloque `finally`, libera `AudioFocus` al pausar/terminar/cerrar y
 * evita llamar `setPlaybackParams` con el reproductor en pausa (quirk de Android que auto-arranca).
 */
internal class NanoVoiceNotePlayer(context: Context) {
    private val appContext = context.applicationContext
    private val audioManager = appContext.getSystemService(AudioManager::class.java)
    private var mediaPlayer: MediaPlayer? = null
    private var focusRequest: AudioFocusRequest? = null
    private var activePath: String? = null
    private var pendingSpeed: Float = 1.0f

    private val audioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        if (change == AudioManager.AUDIOFOCUS_LOSS || change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) {
            runCatching { if (mediaPlayer?.isPlaying == true) mediaPlayer?.pause() }
        }
    }

    private fun resolvePlayableTarget(rawPath: String): Pair<Uri?, File?> {
        val trimmed = rawPath.trim()
        if (trimmed.startsWith("content://", ignoreCase = true)) {
            return Uri.parse(trimmed) to null
        }
        val decodedPath = if (trimmed.startsWith("file://", ignoreCase = true)) {
            runCatching { Uri.parse(trimmed).path }.getOrNull() ?: trimmed.removePrefix("file://")
        } else trimmed
        return null to File(decodedPath)
    }

    /** Inicia o reanuda [path] aplicando [speed] real y posición opcional [positionMs]. */
    fun play(path: String, speed: Float, positionMs: Int, result: MethodChannel.Result) {
        val (contentUri, file) = resolvePlayableTarget(path)
        if (contentUri == null && (file == null || !file.exists())) {
            result.error("file_not_found", "Audio no encontrado: $path", null)
            return
        }
        val key = contentUri?.toString() ?: file!!.absolutePath
        pendingSpeed = speed.coerceIn(0.5f, 2.5f)
        try {
            val existing = mediaPlayer
            if (existing != null && activePath == key) {
                requestTransientFocus()
                if (positionMs >= 0) existing.seekTo(positionMs)
                applySpeedAndStart(existing)
                result.success(true)
                return
            }
            releasePlayerOnly()
            requestTransientFocus()
            activePath = key
            mediaPlayer = MediaPlayer().apply {
                setAudioAttributes(audioAttributes)
                if (contentUri != null) setDataSource(appContext, contentUri) else setDataSource(file!!.absolutePath)
                prepare()
                if (positionMs > 0) seekTo(positionMs.coerceAtMost(duration))
                setOnCompletionListener { abandonFocus() }
                applySpeedAndStart(this)
            }
            result.success(true)
        } catch (e: Exception) {
            close()
            result.error("play_error", e.message, null)
        }
    }

    /** Pausa conservando la posición exacta de reproducción y libera `AudioFocus`. */
    fun pause(result: MethodChannel.Result) {
        runCatching { if (mediaPlayer?.isPlaying == true) mediaPlayer?.pause() }
        abandonFocus()
        result.success(true)
    }

    /** Detiene y libera por completo el reproductor activo. */
    fun stop(result: MethodChannel.Result) {
        close()
        result.success(true)
    }

    /** Salta a [positionMs] milisegundos dentro de la pista cargada. */
    fun seek(positionMs: Int, result: MethodChannel.Result) {
        val mp = mediaPlayer ?: return result.success(false)
        runCatching {
            mp.seekTo(positionMs.coerceIn(0, mp.duration.coerceAtLeast(0)))
            result.success(true)
        }.onFailure { result.success(false) }
    }

    /** Cambia la velocidad real de reproducción sin auto-arrancar un audio en pausa. */
    fun setSpeed(speed: Float, result: MethodChannel.Result) {
        pendingSpeed = speed.coerceIn(0.5f, 2.5f)
        val mp = mediaPlayer
        if (mp != null && mp.isPlaying) {
            runCatching { mp.playbackParams = PlaybackParams().setSpeed(pendingSpeed) }
        }
        result.success(true)
    }

    /** Devuelve estado real de hardware (`playing`, `positionMs`, `durationMs`, `path`). */
    fun getStatus(result: MethodChannel.Result) {
        val mp = mediaPlayer
        if (mp == null) {
            result.success(mapOf("playing" to false, "positionMs" to 0, "durationMs" to 0, "path" to null))
            return
        }
        val status = runCatching {
            mapOf(
                "playing" to mp.isPlaying,
                "positionMs" to mp.currentPosition.coerceAtLeast(0),
                "durationMs" to mp.duration.coerceAtLeast(0),
                "path" to activePath,
            )
        }.getOrElse { mapOf("playing" to false, "positionMs" to 0, "durationMs" to 0, "path" to null) }
        result.success(status)
    }

    /** Extrae duración real en milisegundos garantizando `release()` de [MediaMetadataRetriever]. */
    fun getDuration(path: String, result: MethodChannel.Result) {
        val (contentUri, file) = resolvePlayableTarget(path)
        if (contentUri == null && (file == null || !file.exists())) return result.success(0L)
        val mmr = MediaMetadataRetriever()
        try {
            if (contentUri != null) mmr.setDataSource(appContext, contentUri) else mmr.setDataSource(file!!.absolutePath)
            val durStr = mmr.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
            result.success(durStr?.toLongOrNull() ?: 0L)
        } catch (_: Exception) {
            result.success(0L)
        } finally {
            runCatching { mmr.release() }
        }
    }

    private fun applySpeedAndStart(mp: MediaPlayer) {
        val ok = runCatching {
            mp.playbackParams = PlaybackParams().setSpeed(pendingSpeed)
            if (!mp.isPlaying) mp.start()
            true
        }.getOrDefault(false)
        if (!ok && !mp.isPlaying) mp.start()
    }

    private fun requestTransientFocus() {
        val req = focusRequest ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            .setAudioAttributes(audioAttributes)
            .setOnAudioFocusChangeListener(focusListener)
            .build()
            .also { focusRequest = it }
        audioManager?.requestAudioFocus(req)
    }

    private fun abandonFocus() {
        focusRequest?.let { audioManager?.abandonAudioFocusRequest(it) }
    }

    private fun releasePlayerOnly() {
        runCatching {
            mediaPlayer?.apply {
                if (isPlaying) stop()
                release()
            }
        }
        mediaPlayer = null
        activePath = null
    }

    fun close() {
        releasePlayerOnly()
        abandonFocus()
    }
}
