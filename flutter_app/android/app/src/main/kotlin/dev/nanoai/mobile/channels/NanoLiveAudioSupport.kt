package dev.nanoai.mobile.channels

import android.annotation.SuppressLint
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.AudioTrack
import android.media.MediaRecorder
import android.media.audiofx.AcousticEchoCanceler
import android.media.audiofx.AutomaticGainControl
import android.media.audiofx.NoiseSuppressor
import android.os.Build
import kotlin.math.sqrt

/**
 * Utilidades de hardware para salida PCM 24kHz, efectos AEC/NS/AGC y cálculo RMS.
 */
internal object NanoLiveAudioSupport {
    const val MIC_RATE = 16000
    const val OUT_RATE = 24000
    const val FRAME_BYTES = 640 // 20 ms a 16 kHz mono 16-bit

    data class Effects(
        val aec: AcousticEchoCanceler?,
        val ns: NoiseSuppressor?,
        val agc: AutomaticGainControl?,
    ) {
        fun release() {
            runCatching { aec?.release() }
            runCatching { ns?.release() }
            runCatching { agc?.release() }
        }
    }

    fun attachEffects(sessionId: Int): Effects = Effects(
        aec = if (AcousticEchoCanceler.isAvailable()) {
            AcousticEchoCanceler.create(sessionId)?.apply { enabled = true }
        } else null,
        ns = if (NoiseSuppressor.isAvailable()) {
            NoiseSuppressor.create(sessionId)?.apply { enabled = true }
        } else null,
        agc = if (AutomaticGainControl.isAvailable()) {
            AutomaticGainControl.create(sessionId)?.apply { enabled = true }
        } else null,
    )

    fun buildOutputTrack(isCommunication: Boolean = true): AudioTrack {
        val minOut = AudioTrack.getMinBufferSize(
            OUT_RATE,
            AudioFormat.CHANNEL_OUT_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
        ).coerceAtLeast(4800)
        val usage = if (isCommunication) {
            AudioAttributes.USAGE_VOICE_COMMUNICATION
        } else {
            AudioAttributes.USAGE_MEDIA
        }
        return AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(usage)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build(),
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(OUT_RATE)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build(),
            )
            .setTransferMode(AudioTrack.MODE_STREAM)
            .setBufferSizeInBytes((minOut * 4).coerceAtLeast(19200))
            .build()
    }

    fun normalizedRms(pcm: ByteArray, length: Int): Double {
        val samples = length / 2
        if (samples <= 0) return 0.0
        var sum = 0.0
        var i = 0
        while (i + 1 < length) {
            val lo = pcm[i].toInt() and 0xFF
            val hi = pcm[i + 1].toInt()
            val sample = (hi shl 8) or lo
            val norm = sample / 32768.0
            sum += norm * norm
            i += 2
        }
        return (sqrt(sum / samples) * 3.2).coerceIn(0.0, 1.0)
    }

    fun requestVoiceFocus(
        manager: AudioManager?,
        exclusive: Boolean = true,
        onFocusChange: ((Int) -> Unit)? = null,
    ): AudioFocusRequest? {
        if (manager == null) return null
        val focusGain = if (exclusive) {
            AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE
        } else {
            AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK
        }
        val usage = if (exclusive) {
            AudioAttributes.USAGE_VOICE_COMMUNICATION
        } else {
            AudioAttributes.USAGE_ASSISTANT
        }
        val listener = AudioManager.OnAudioFocusChangeListener { change ->
            onFocusChange?.invoke(change)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val req = AudioFocusRequest.Builder(focusGain)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(usage)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build(),
                )
                .setOnAudioFocusChangeListener(listener)
                .build()
            manager.requestAudioFocus(req)
            return req
        }
        @Suppress("DEPRECATION")
        manager.requestAudioFocus(
            listener,
            if (exclusive) AudioManager.STREAM_VOICE_CALL else AudioManager.STREAM_MUSIC,
            focusGain,
        )
        return null
    }

    fun abandonVoiceFocus(manager: AudioManager?, request: AudioFocusRequest?) {
        if (manager == null) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && request != null) {
            manager.abandonAudioFocusRequest(request)
        } else {
            @Suppress("DEPRECATION")
            manager.abandonAudioFocus(null)
        }
    }

    /** Enruta al altavoz principal solo si no hay audífonos cableados ni Bluetooth. */
    fun routeSpeakerIfNoHeadset(manager: AudioManager?) {
        if (manager == null) return
        val devices = manager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        val hasExternal = devices.any {
            it.type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
                it.type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES ||
                it.type == AudioDeviceInfo.TYPE_USB_HEADSET ||
                it.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO ||
                it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                    it.type == AudioDeviceInfo.TYPE_BLE_HEADSET)
        }
        if (hasExternal) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val speaker = devices.firstOrNull { it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER }
            if (speaker != null) manager.setCommunicationDevice(speaker)
        } else {
            @Suppress("DEPRECATION")
            manager.isSpeakerphoneOn = true
        }
    }

    fun clearCommunicationRouting(manager: AudioManager?) {
        if (manager == null) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            manager.clearCommunicationDevice()
        } else {
            @Suppress("DEPRECATION")
            manager.isSpeakerphoneOn = false
        }
    }

    /** Crea e inicializa un `AudioRecord` PCM 16kHz listo para comunicación full-duplex. */
    @SuppressLint("MissingPermission")
    fun buildInputRecorder(): AudioRecord? {
        val minRec = AudioRecord.getMinBufferSize(
            MIC_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
        ).coerceAtLeast(FRAME_BYTES * 4)
        val created = AudioRecord(
            MediaRecorder.AudioSource.VOICE_COMMUNICATION,
            MIC_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
            minRec,
        )
        if (created.state == AudioRecord.STATE_INITIALIZED) return created
        created.release()
        return null
    }
}
