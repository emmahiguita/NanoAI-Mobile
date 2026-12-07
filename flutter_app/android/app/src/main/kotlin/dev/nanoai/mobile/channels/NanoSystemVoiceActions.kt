package dev.nanoai.mobile.channels

import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.media.AudioManager
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.SystemClock
import android.provider.AlarmClock
import android.view.KeyEvent
import io.flutter.plugin.common.MethodChannel

/**
 * Acciones nativas universales de sistema y multimedia para el agente de voz.
 *
 * QUÉ HACE: ejecuta control multimedia (`MediaKeyEvent`), volumen, linterna, batería,
 * temporizadores/alarmas y marcador telefónico; delega visión/red en [NanoScreenVisionCapture].
 * CÓMO FUNCIONA: invoca servicios estándar de Android (`AudioManager`, `CameraManager`,
 * `AlarmClock`) con manejo defensivo y sin bloquear el hilo principal.
 * POR QUÉ EXISTE: mantiene `SpeechChannelHandler` y cada módulo nativo por debajo de 199 líneas.
 */
internal class NanoSystemVoiceActions(context: Context) {

    private val appContext = context.applicationContext
    private val visionCapture = NanoScreenVisionCapture(appContext)

    fun close() {
        visionCapture.close()
    }

    fun getNetworkTransport(): String = visionCapture.getNetworkTransport()

    fun captureScreenJpeg(maxWidth: Int, quality: Int, result: MethodChannel.Result) =
        visionCapture.captureScreenJpeg(maxWidth, quality, result)

    /** Controla cualquier reproductor activo (Spotify, YouTube Music, etc.) vía MediaKeyEvent. */
    fun mediaControl(action: String): Boolean {
        val keyCode = when (action.lowercase()) {
            "play_pause", "toggle" -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
            "play" -> KeyEvent.KEYCODE_MEDIA_PLAY
            "pause" -> KeyEvent.KEYCODE_MEDIA_PAUSE
            "next" -> KeyEvent.KEYCODE_MEDIA_NEXT
            "previous", "prev" -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
            "stop" -> KeyEvent.KEYCODE_MEDIA_STOP
            else -> return false
        }
        val audio = appContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return false
        val now = SystemClock.uptimeMillis()
        return runCatching {
            audio.dispatchMediaKeyEvent(KeyEvent(now, now, KeyEvent.ACTION_DOWN, keyCode, 0))
            audio.dispatchMediaKeyEvent(KeyEvent(now, now, KeyEvent.ACTION_UP, keyCode, 0))
            true
        }.getOrDefault(false)
    }

    /** Ajusta o consulta el volumen del stream multimedia (o timbre/alarma). */
    fun volumeControl(action: String, streamName: String?): Map<String, Any> {
        val audio = appContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            ?: return mapOf("ok" to false, "error" to "AudioManager no disponible")
        val stream = when (streamName?.lowercase()) {
            "ring", "timbre" -> AudioManager.STREAM_RING
            "alarm", "alarma" -> AudioManager.STREAM_ALARM
            else -> AudioManager.STREAM_MUSIC
        }
        val ok = runCatching {
            when (action.lowercase()) {
                "up", "subir" -> audio.adjustStreamVolume(stream, AudioManager.ADJUST_RAISE, AudioManager.FLAG_SHOW_UI)
                "down", "bajar" -> audio.adjustStreamVolume(stream, AudioManager.ADJUST_LOWER, AudioManager.FLAG_SHOW_UI)
                "mute", "silencio" -> audio.adjustStreamVolume(stream, AudioManager.ADJUST_MUTE, AudioManager.FLAG_SHOW_UI)
                "unmute", "activar" -> audio.adjustStreamVolume(stream, AudioManager.ADJUST_UNMUTE, AudioManager.FLAG_SHOW_UI)
                "status" -> Unit
                else -> return mapOf("ok" to false, "error" to "Acción de volumen desconocida: $action")
            }
            true
        }.getOrDefault(false)
        val cur = audio.getStreamVolume(stream)
        val max = audio.getStreamMaxVolume(stream).coerceAtLeast(1)
        return mapOf("ok" to ok, "volume" to cur, "max" to max, "percent" to (cur * 100 / max))
    }

    /** Enciende o apaga la linterna trasera usando CameraManager. */
    fun setTorch(enabled: Boolean): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        val cm = appContext.getSystemService(Context.CAMERA_SERVICE) as? CameraManager ?: return false
        return runCatching {
            val camId = cm.cameraIdList.firstOrNull { id ->
                cm.getCameraCharacteristics(id).get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
            } ?: return false
            cm.setTorchMode(camId, enabled)
            true
        }.getOrDefault(false)
    }

    /** Devuelve porcentaje actual de batería y estado de carga. */
    fun getBatteryStatus(): Map<String, Any> {
        val intent = appContext.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val level = intent?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
        val scale = intent?.getIntExtra(BatteryManager.EXTRA_SCALE, 100) ?: 100
        val status = intent?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
        val charging = status == BatteryManager.BATTERY_STATUS_CHARGING ||
            status == BatteryManager.BATTERY_STATUS_FULL
        val pct = if (level >= 0 && scale > 0) (level * 100) / scale else -1
        return mapOf("ok" to (pct >= 0), "percent" to pct, "charging" to charging)
    }

    /** Crea un temporizador en el reloj del sistema. */
    fun setTimer(seconds: Int, label: String?): Boolean {
        if (seconds <= 0) return false
        val intent = Intent(AlarmClock.ACTION_SET_TIMER).apply {
            putExtra(AlarmClock.EXTRA_LENGTH, seconds)
            putExtra(AlarmClock.EXTRA_SKIP_UI, true)
            if (!label.isNullOrBlank()) putExtra(AlarmClock.EXTRA_MESSAGE, label)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return runCatching { appContext.startActivity(intent); true }.getOrDefault(false)
    }

    /** Crea una alarma en el reloj del sistema. */
    fun setAlarm(hour: Int, minute: Int, label: String?): Boolean {
        if (hour !in 0..23 || minute !in 0..59) return false
        val intent = Intent(AlarmClock.ACTION_SET_ALARM).apply {
            putExtra(AlarmClock.EXTRA_HOUR, hour)
            putExtra(AlarmClock.EXTRA_MINUTES, minute)
            putExtra(AlarmClock.EXTRA_SKIP_UI, true)
            if (!label.isNullOrBlank()) putExtra(AlarmClock.EXTRA_MESSAGE, label)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return runCatching { appContext.startActivity(intent); true }.getOrDefault(false)
    }

    /** Abre el marcador telefónico con el número indicado (sin llamar sin confirmación). */
    fun dialNumber(phone: String): Boolean {
        val clean = phone.filter { it.isDigit() || it == '+' || it == '*' || it == '#' }
        if (clean.isEmpty()) return false
        val intent = Intent(Intent.ACTION_DIAL, Uri.parse("tel:$clean")).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return runCatching { appContext.startActivity(intent); true }.getOrDefault(false)
    }
}
