package dev.nanoai.mobile.services

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

/**
 * Servicio en primer plano para mantener la sesión de voz activa fuera de Nano.
 *
 * QUÉ HACE: conserva el acceso al micrófono (foregroundServiceType="microphone")
 * cuando Nano pasa a segundo plano al navegar entre WhatsApp, Telegram u otras apps.
 * CÓMO FUNCIONA: garantiza `startForeground()` antes de permitir cualquier `stopSelf()`
 * para evitar `ForegroundServiceDidNotStartInTimeException` en Android 12–15.
 * POR QUÉ EXISTE: si una sesión de voz falla en pocos milisegundos, detener el
 * servicio antes de `onStartCommand()` cerraba toda la app.
 */
class NanoVoiceForegroundService : Service() {
    companion object {
        private const val CHANNEL_ID = "nano_voice_live"
        private const val NOTIF_ID = 4901

        @Volatile private var foregroundPosted = false
        @Volatile private var pendingStop = false
        @Volatile private var startRequested = false

        fun start(context: Context) {
            pendingStop = false
            startRequested = true
            val intent = Intent(context, NanoVoiceForegroundService::class.java)
            runCatching {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
            }
        }

        fun stop(context: Context) {
            if (!startRequested && !foregroundPosted) return
            if (!foregroundPosted) {
                // Diferir el cierre hasta que onStartCommand publique startForeground().
                pendingStop = true
                return
            }
            startRequested = false
            pendingStop = false
            runCatching {
                context.stopService(Intent(context, NanoVoiceForegroundService::class.java))
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        postForegroundNotification()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        postForegroundNotification()
        if (pendingStop) {
            pendingStop = false
            startRequested = false
            stopSelf(startId)
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        NanoVoiceOverlayAnchor.detach()
        foregroundPosted = false
        startRequested = false
        pendingStop = false
        super.onDestroy()
    }

    private fun postForegroundNotification() {
        ensureChannel()
        val notification = Notification.Builder(this, CHANNEL_ID)
            .setContentTitle("Nano Voz activa")
            .setContentText("Escuchando comandos incluso fuera de Nano")
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setOngoing(true)
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            startForeground(NOTIF_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE)
        } else {
            startForeground(NOTIF_ID, notification)
        }
        foregroundPosted = true
        NanoVoiceOverlayAnchor.attach(this)
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Nano Voz en vivo",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Mantiene la conversación de voz activa mientras usas otras apps"
        }
        manager.createNotificationChannel(channel)
    }
}
