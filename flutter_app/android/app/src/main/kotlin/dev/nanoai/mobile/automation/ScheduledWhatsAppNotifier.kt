package dev.nanoai.mobile.automation

import android.content.Context
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import dev.nanoai.mobile.R
import dev.nanoai.mobile.notifications.NanoOwnNotificationChannels
import dev.nanoai.mobile.services.NanoOwlNotificationBadge

/**
 * QUÉ HACE: Publica avisos de fallos o incertidumbres desde alarmas programadas
 * de WhatsApp sin depender de una Activity viva.
 * CÓMO FUNCIONA: Verifica el permiso POST_NOTIFICATIONS, usa el icono oficial de
 * Nano, adjunta un PendingIntent hacia /automation y activa el badge del Búho.
 * POR QUÉ: Evita SecurityException en Android 13+ y permite al usuario tocar la
 * notificación para abrir directamente Nano y revisar la regla programada.
 */
internal object ScheduledWhatsAppNotifier {
    fun failure(context: Context, recipient: String, reason: String) {
        if (!NanoOwnNotificationChannels.canPostNotifications(context)) return
        NanoOwnNotificationChannels.ensureChannels(context)

        val notifId = ((recipient + System.currentTimeMillis()).hashCode() and 0x0FFF) + 0x4D00
        val openPending = NanoOwnNotificationChannels.buildRoutePendingIntent(
            context = context,
            requestCode = notifId,
            route = "/automation",
        )
        val notification = NotificationCompat.Builder(
            context,
            NanoOwnNotificationChannels.SCHEDULED_CHANNEL_ID,
        )
            .setSmallIcon(R.drawable.ic_nano_confirmation)
            .setContentTitle("Revisa el mensaje de $recipient")
            .setContentText(reason)
            .setStyle(NotificationCompat.BigTextStyle().bigText(reason))
            .setContentIntent(openPending)
            .addAction(0, "Revisar en Nano", openPending)
            .setAutoCancel(true)
            .setCategory(NotificationCompat.CATEGORY_STATUS)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .build()

        try {
            NotificationManagerCompat.from(context).notify(notifId, notification)
            NanoOwlNotificationBadge.notifyPending("/automation")
        } catch (_: SecurityException) {
            // Permiso revocado en caliente: degradación silenciosa sin crash.
        }
    }
}
