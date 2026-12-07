package dev.nanoai.mobile.audio

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build
import androidx.annotation.OptIn
import androidx.core.app.NotificationCompat
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.offline.Download
import androidx.media3.exoplayer.offline.DownloadManager
import androidx.media3.exoplayer.offline.DownloadService
import androidx.media3.exoplayer.scheduler.Scheduler
import androidx.media3.exoplayer.workmanager.WorkManagerScheduler

/**
 * QUÉ HACE:
 * Servicio en primer plano (`dataSync`) respaldado por Media3 `DownloadService` + `WorkManagerScheduler`
 * que ejecuta y reanuda descargas offline de audio autorizado respetando política Wi-Fi-only.
 *
 * CÓMO FUNCIONA:
 * - Reutiliza el singleton `NanoAudioCacheStore.downloadManager(this)` sin duplicar `SimpleCache`.
 * - Crea el canal de notificación `nano_audio_downloads` en Android 8+ con progreso real sin
 *   añadir la dependencia pesada `media3-ui`.
 *
 * POR QUÉ EXISTE:
 * Permite descargas persistentes con reanudación automática al recuperar Wi-Fi (< 199 líneas).
 */
@OptIn(UnstableApi::class)
class NanoAudioDownloadService : DownloadService(
    NOTIFICATION_ID,
    DEFAULT_FOREGROUND_NOTIFICATION_UPDATE_INTERVAL,
) {
    override fun onCreate() {
        ensureNotificationChannel(this)
        super.onCreate()
    }

    override fun getDownloadManager(): DownloadManager = NanoAudioCacheStore.downloadManager(this)

    override fun getScheduler(): Scheduler = WorkManagerScheduler(this, WORK_NAME)

    override fun getForegroundNotification(
        downloads: MutableList<Download>,
        notMetRequirements: Int,
    ): Notification {
        val active = downloads.count { it.state == Download.STATE_DOWNLOADING || it.state == Download.STATE_QUEUED }
        val avgProgress = downloads
            .map { it.percentDownloaded }
            .filter { it >= 0f }
            .average()
            .takeIf { !it.isNaN() }
            ?.toInt()
            ?.coerceIn(0, 100) ?: 0
        val title = if (notMetRequirements != 0) {
            "Esperando Wi-Fi para descargas de audio"
        } else {
            "Descargando audio offline ($active)"
        }
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle(title)
            .setContentText(if (notMetRequirements != 0) "Se reanudará automáticamente en Wi-Fi" else "$avgProgress %")
            .setProgress(100, avgProgress, active > 0 && avgProgress == 0)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .build()
    }

    companion object {
        private const val NOTIFICATION_ID = 4109
        private const val CHANNEL_ID = "nano_audio_downloads"
        private const val WORK_NAME = "nano_audio_download_work"

        private fun ensureNotificationChannel(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
            if (nm.getNotificationChannel(CHANNEL_ID) != null) return
            val ch = NotificationChannel(
                CHANNEL_ID,
                "Descargas de audio offline",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Progreso de descargas de audio autorizado en Nano Audio Core"
                setShowBadge(false)
            }
            nm.createNotificationChannel(ch)
        }
    }
}
