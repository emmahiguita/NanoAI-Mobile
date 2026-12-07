package dev.nanoai.mobile.notifications

import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.Person
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import dev.nanoai.mobile.MainActivity
import dev.nanoai.mobile.R
import dev.nanoai.mobile.services.NanoOwlNotificationBadge
import java.util.concurrent.atomic.AtomicInteger

/**
 * QUÉ HACE: Construye y publica las notificaciones propias de avisos de Nano Mobile
 * con estilo conversacional (`MessagingStyle`), icono circular de alto contraste del Búho
 * y accesos directos dinámicos.
 * CÓMO FUNCIONA: Usa `NanoNotificationIconFactory` para el avatar de `Nano AI` y
 * `R.drawable.ic_stat_nano_owl` para el icono de barra de estado.
 * POR QUÉ: Garantiza que el icono de Nano sea siempre visible tanto en modo claro como oscuro
 * manteniendo el archivo por debajo de 200 líneas.
 */
object NanoOwnNotificationsPresenter {
    private val noticeSequence = AtomicInteger(0x4E50)
    private const val NANO_ACCENT_COLOR = 0xFF6D28D9.toInt()

    internal fun nanoPerson(context: Context): Person =
        Person.Builder()
            .setName("Nano AI")
            .setKey("nano_ai_assistant")
            .setIcon(NanoNotificationIconFactory.owlPersonIcon(context))
            .setImportant(true)
            .build()

    internal fun publishConversationShortcut(
        context: Context,
        shortcutId: String,
        label: String,
        route: String,
    ) {
        runCatching {
            val person = nanoPerson(context)
            val intent = Intent(context, MainActivity::class.java).apply {
                action = Intent.ACTION_VIEW
                putExtra("route", route)
                dev.nanoai.mobile.NanoInternalIntentGuard.stamp(context, this)
            }
            val shortcut = ShortcutInfoCompat.Builder(context, shortcutId)
                .setShortLabel(label)
                .setLongLived(true)
                .setPerson(person)
                .setCategories(setOf("androidx.core.app.NotificationCompat.CATEGORY_CONVERSATION", NotificationCompat.CATEGORY_MESSAGE))
                .setIcon(NanoNotificationIconFactory.owlPersonIcon(context))
                .setIntent(intent)
                .build()
            ShortcutManagerCompat.pushDynamicShortcut(context, shortcut)
        }
    }

    /**
     * Publica un aviso propio de regla o recordatorio con el icono oficial de Nano.
     */
    fun notifyRuleEvent(
        context: Context,
        title: String,
        body: String,
        route: String = "/automation/messages",
    ): Boolean {
        if (!NanoOwnNotificationChannels.canPostNotifications(context)) return false
        if (title.isBlank() && body.isBlank()) return false
        NanoOwnNotificationChannels.ensureChannels(context)

        val notificationId = noticeSequence.updateAndGet { current ->
            if (current >= 0x4EFF) 0x4E50 else current + 1
        }
        val shortcutId = "nano_notice_conversation"
        publishConversationShortcut(context, shortcutId, "Avisos de Nano AI", route)

        val openPending = NanoOwnNotificationChannels.buildRoutePendingIntent(
            context = context,
            requestCode = notificationId,
            route = route,
        )
        val attachPending = NanoOwnNotificationChannels.buildRoutePendingIntent(
            context = context,
            requestCode = notificationId + 0x100,
            route = "/automation/messages",
            extras = mapOf("nano_action" to "open_composer"),
        )
        val bubblePending = NanoOwnNotificationChannels.buildBubblePendingIntent(
            context = context,
            requestCode = notificationId + 0x200,
            route = route,
        )
        val owlIcon = NanoNotificationIconFactory.owlPersonIcon(context)
        val bubbleMetadata = NotificationCompat.BubbleMetadata.Builder(bubblePending, owlIcon)
            .setDesiredHeight(600)
            .setAutoExpandBubble(false)
            .setSuppressNotification(false)
            .build()
        val person = nanoPerson(context)
        val style = NotificationCompat.MessagingStyle(person)
            .setConversationTitle(title.ifBlank { "Nano AI" })
            .addMessage(body, System.currentTimeMillis(), person)

        val largeIcon = NanoNotificationIconFactory.owlAvatarBitmap(context)

        val notification = NotificationCompat.Builder(
            context,
            NanoOwnNotificationChannels.NOTICE_CHANNEL_ID,
        )
            .setSmallIcon(R.drawable.ic_stat_nano_owl)
            .setColor(NANO_ACCENT_COLOR)
            .setLargeIcon(largeIcon)
            .setSubText("Nano AI")
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(style)
            .setShortcutId(shortcutId)
            .setContentIntent(openPending)
            .setBubbleMetadata(bubbleMetadata)
            .addAction(R.drawable.ic_stat_nano_owl, "Abrir en Nano", openPending)
            .addAction(R.drawable.ic_stat_nano_owl, "Adjuntar en Nano", attachPending)
            .setGroup(NanoOwnNotificationChannels.NOTICES_GROUP_KEY)
            .setAutoCancel(true)
            .setCategory(NotificationCompat.CATEGORY_MESSAGE)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setDefaults(NotificationCompat.DEFAULT_ALL)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .build()

        val summary = NotificationCompat.Builder(
            context,
            NanoOwnNotificationChannels.NOTICE_CHANNEL_ID,
        )
            .setSmallIcon(R.drawable.ic_stat_nano_owl)
            .setColor(NANO_ACCENT_COLOR)
            .setLargeIcon(largeIcon)
            .setContentTitle("Nano AI")
            .setContentText("Avisos y notificaciones activas")
            .setGroup(NanoOwnNotificationChannels.NOTICES_GROUP_KEY)
            .setGroupSummary(true)
            .setContentIntent(openPending)
            .setBubbleMetadata(bubbleMetadata)
            .setAutoCancel(true)
            .build()

        return try {
            val manager = NotificationManagerCompat.from(context)
            manager.notify(notificationId, notification)
            manager.notify(NanoOwnNotificationChannels.NOTICE_SUMMARY_ID, summary)
            NanoOwlNotificationBadge.notifyPending(route)
            true
        } catch (_: SecurityException) {
            false
        }
    }

    /**
     * Delega la publicación de notificaciones completas de mensajes/borradores en NanoDraftNotificationPresenter.
     */
    fun notifyDraftReady(context: Context, payload: Map<String, Any?>): Boolean =
        NanoDraftNotificationPresenter.notifyDraftReady(
            context,
            nanoPerson(context),
            payload,
        )
}
