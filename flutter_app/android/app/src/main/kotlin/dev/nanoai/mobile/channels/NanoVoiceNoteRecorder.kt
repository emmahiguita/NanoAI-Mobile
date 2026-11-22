package dev.nanoai.mobile.channels

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.MediaMetadataRetriever
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.os.Build
import android.util.Log
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Grabación y reproducción de archivos de notas de voz (.m4a) para el canal de audio.
 *
 * QUÉ HACE: encapsula MediaPlayer y MediaRecorder fuera de SpeechChannelHandler.
 * CÓMO FUNCIONA: gestiona el ciclo de vida del archivo temporal en cacheDir/nano_voice_notes.
 * POR QUÉ: aplica SRP y mantiene cada archivo de canales bajo el límite de 199 líneas.
 */
internal class NanoVoiceNoteRecorder(private val context: Context) {
    companion object {
        private const val TAG = "NanoSpeech"
    }

    private var mediaPlayer: MediaPlayer? = null
    private var mediaRecorder: MediaRecorder? = null
    private var activeRecordingFile: File? = null

    fun playAudioFile(path: String, result: MethodChannel.Result) {
        try {
            mediaPlayer?.stop()
            mediaPlayer?.release()
            mediaPlayer = null

            val clean = path.replaceFirst("file://", "")
            val file = File(clean)
            if (!file.exists()) {
                result.error("file_not_found", "Audio file does not exist: $path", null)
                return
            }
            mediaPlayer = MediaPlayer().apply {
                setDataSource(file.absolutePath)
                prepare()
                setOnCompletionListener {
                    it.release()
                    mediaPlayer = null
                }
                start()
            }
            result.success(true)
        } catch (e: Exception) {
            result.error("play_error", e.message, null)
        }
    }

    fun stopAudioFile(result: MethodChannel.Result) {
        try {
            mediaPlayer?.stop()
            mediaPlayer?.release()
            mediaPlayer = null
            result.success(true)
        } catch (e: Exception) {
            result.error("stop_error", e.message, null)
        }
    }

    fun getAudioDuration(path: String, result: MethodChannel.Result) {
        try {
            val clean = path.replaceFirst("file://", "")
            val file = File(clean)
            if (!file.exists()) {
                result.success(0L)
                return
            }
            val mmr = MediaMetadataRetriever()
            mmr.setDataSource(file.absolutePath)
            val durStr = mmr.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
            mmr.release()
            result.success(durStr?.toLongOrNull() ?: 0L)
        } catch (_: Exception) {
            result.success(0L)
        }
    }

    fun startRecordingAudio(result: MethodChannel.Result) {
        if (context.checkSelfPermission(Manifest.permission.RECORD_AUDIO)
            != PackageManager.PERMISSION_GRANTED
        ) {
            result.error("mic_permission_denied", "Permiso de microfono no concedido", null)
            return
        }
        try {
            cancelRecordingInternal()
            val cacheDir = File(context.cacheDir, "nano_voice_notes").apply { mkdirs() }
            val file = File(cacheDir, "voice_${System.currentTimeMillis()}.m4a")
            activeRecordingFile = file

            val rec = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(context)
            } else {
                @Suppress("DEPRECATION")
                MediaRecorder()
            }
            rec.apply {
                setAudioSource(MediaRecorder.AudioSource.MIC)
                setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                setAudioSamplingRate(44100)
                setAudioEncodingBitRate(128000)
                setOutputFile(file.absolutePath)
                prepare()
                start()
            }
            mediaRecorder = rec
            result.success(file.absolutePath)
        } catch (e: Exception) {
            Log.e(TAG, "Error iniciando grabacion de audio: ${e.message}", e)
            cancelRecordingInternal()
            result.error("record_error", e.message, null)
        }
    }

    fun stopRecordingAudio(result: MethodChannel.Result) {
        try {
            val rec = mediaRecorder
            val file = activeRecordingFile
            if (rec != null) {
                runCatching { rec.stop() }
                rec.release()
                mediaRecorder = null
            }
            activeRecordingFile = null
            if (file != null && file.exists() && file.length() > 0) {
                result.success(file.absolutePath)
            } else {
                result.error("empty_audio", "El archivo de audio grabado esta vacio", null)
            }
        } catch (e: Exception) {
            cancelRecordingInternal()
            result.error("stop_error", e.message, null)
        }
    }

    fun cancelRecordingAudio(result: MethodChannel.Result) {
        cancelRecordingInternal()
        result.success(true)
    }

    fun cancelRecordingInternal() {
        runCatching {
            mediaRecorder?.apply {
                runCatching { stop() }
                release()
            }
        }
        mediaRecorder = null
        runCatching { activeRecordingFile?.delete() }
        activeRecordingFile = null
    }

    fun close() {
        runCatching {
            mediaPlayer?.stop()
            mediaPlayer?.release()
        }
        mediaPlayer = null
        cancelRecordingInternal()
    }
}
