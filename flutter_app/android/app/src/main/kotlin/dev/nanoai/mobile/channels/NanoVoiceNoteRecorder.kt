package dev.nanoai.mobile.channels

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.MediaRecorder
import android.os.Build
import android.util.Log
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Grabación de notas de voz (.m4a) y fachada de reproducción delegada en [NanoVoiceNotePlayer].
 *
 * QUÉ HACE:
 * Gestiona la captura AAC de notas de voz en `cacheDir/nano_voice_notes` y delega toda la
 * reproducción (AudioFocus, pausa/reanudación, velocidad real y seek) en [NanoVoiceNotePlayer].
 *
 * POR QUÉ EXISTE:
 * Separa grabación y reproducción por responsabilidad única (SRP) manteniendo cada archivo < 199 líneas.
 */
internal class NanoVoiceNoteRecorder(private val context: Context) {
    companion object {
        private const val TAG = "NanoSpeech"
    }

    private val player = NanoVoiceNotePlayer(context)
    private var mediaRecorder: MediaRecorder? = null
    private var activeRecordingFile: File? = null

    fun playAudioFile(
        path: String,
        speed: Float = 1.0f,
        positionMs: Int = -1,
        result: MethodChannel.Result,
    ) = player.play(path, speed, positionMs, result)

    fun pauseAudioFile(result: MethodChannel.Result) = player.pause(result)
    fun stopAudioFile(result: MethodChannel.Result) = player.stop(result)
    fun seekAudioFile(positionMs: Int, result: MethodChannel.Result) = player.seek(positionMs, result)
    fun setAudioSpeed(speed: Float, result: MethodChannel.Result) = player.setSpeed(speed, result)
    fun getAudioStatus(result: MethodChannel.Result) = player.getStatus(result)
    fun getAudioDuration(path: String, result: MethodChannel.Result) = player.getDuration(path, result)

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
        player.close()
        cancelRecordingInternal()
    }
}
