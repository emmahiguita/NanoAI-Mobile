package dev.nanoai.mobile.notifications

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.Person
import androidx.core.app.RemoteInput
import dev.nanoai.mobile.R
import dev.nanoai.mobile.channels.AutomationConfirmationActionReceiver
import dev.nanoai.mobile.services.NanoOwlNotificationBadge

/**
 * QUÉ HACE: Construye y publica la notificación interactiva de Nano AI con el borrador
 * contextual real redactado por el compositor (modelo local o API) para un mensaje entrante.
 * CÓMO FUNCIONA: Presenta el mensaje original del remitente y la respuesta de Nano AI en
 * `MessagingStyle` con el avatar circular de alto contraste del Búho, icono vectorial
 * `ic_stat_nano_owl`, `RemoteInput` inline (`Enviar / Editar`) y deep-link (`Adjuntar en Nano`).
 * POR QUÉ: Unifica el `notifId` por remitente para que un borrador nuevo del mismo chat
 * actualice la misma tarjeta sin duplicados; no publica nada si el usuario lo desactivó.
 */
object NanoDraftNotificationPresenter {
    private const val NANO_ACCENT_COLOR = 0xFF6D28D9.toInt()

    /**
     * Publica la tarjeta solo con un borrador real del compositor y con el
     * interruptor opt-in activo. Sin texto no hay tarjeta: nunca se rellena con
     * una frase pregrabada que luego podría enviarse con «Enviar / Editar».
     */
    fun notifyDraftReady(
        context: Context,
        nanoPerson: Person,
        payload: Map<String, Any?>,
    ): Boolean {
        if (!NanoOwnNotificationChannels.isDraftNotificationsEnabled(context)) return false
        if (!NanoOwnNotificationChannels.canPostNotifications(context)) return false

        val draftId = payload["draftId"]?.toString().orEmpty()
        val sender = payload["sender"]?.toString().orEmpty().trim().ifBlank { "Contacto" }
        val original = payload["originalMessage"]?.toString().orEmpty().trim()
        val effectiveDraft = payload["draftText"]?.toString().orEmpty().trim()
        if (effectiveDraft.isBlank()) return false
        NanoOwnNotificationChannels.ensureChannels(context)

        val senderKey = sender.lowercase()
        val notifId = (senderKey.ifEmpty { draftId }.hashCode() and 0x0FFF) + 0x4F00
        val shortcutId = "nano_chat_${senderKey.hashCode() and 0x7FFFFFFF}"
        NanoOwnNotificationsPresenter.publishConversationShortcut(
            context = context,
            shortcutId = shortcutId,
            label = sender,
            route = "/automation/messages",
        )

        val openPending = NanoOwnNotificationChannels.buildRoutePendingIntent(
            context = context,
            requestCode = notifId,
            route = "/automation/messages",
            extras = mapOf("draftId" to draftId, "sender" to sender),
        )
        val sendIntent = Intent(
            context,
            AutomationConfirmationActionReceiver::class.java,
        ).apply {
            action = NanoOwnNotificationChannels.ACTION_SEND_DRAFT
            putExtra("notificationId", notifId)
            putExtra("draftId", draftId)
            putExtra("draftText", effectiveDraft)
            putExtra("notificationKey", payload["notificationKey"]?.toString().orEmpty())
            putExtra("remoteInputKey", payload["remoteInputKey"]?.toString().orEmpty())
            putExtra("contextFingerprint", payload["contextFingerprint"]?.toString().orEmpty())
            putExtra("actionIndex", (payload["actionIndex"] as? Number)?.toInt() ?: -1)
            putExtra("postTime", (payload["postTime"] as? Number)?.toLong() ?: 0L)
        }
        val mutableFlag = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_MUTABLE
        } else {
            0
        }
        val sendPending = PendingIntent.getBroadcast(
            context,
            notifId + 1,
            sendIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or mutableFlag,
        )
        val remoteInput = RemoteInput.Builder(NanoOwnNotificationChannels.KEY_INLINE_REPLY_TEXT)
            .setLabel("Escribir respuesta o enviar borrador de Nano")
            .build()
        val replyAction = NotificationCompat.Action.Builder(
            R.drawable.ic_stat_nano_owl,
            "Enviar / Editar",
            sendPending,
        ).addRemoteInput(remoteInput).build()

        val senderPerson = Person.Builder().setName(sender).build()
        val now = System.currentTimeMillis()
        val style = NotificationCompat.MessagingStyle(nanoPerson)
            .setConversationTitle("Nano AI · $sender")
        if (original.isNotBlank()) {
            style.addMessage(
                NotificationCompat.MessagingStyle.Message(original, now - 1000L, senderPerson),
            )
        }
        style.addMessage(
            NotificationCompat.MessagingStyle.Message(
                "Borrador Nano: $effectiveDraft",
                now,
                nanoPerson,
            ),
        )

        val bubblePending = NanoOwnNotificationChannels.buildBubblePendingIntent(
            context = context,
            requestCode = notifId + 0x200,
            route = "/automation/messages",
            extras = mapOf(
                "draftId" to draftId,
                "sender" to sender,
                "draftText" to effectiveDraft,
                "nano_action" to "open_chat",
            ),
        )
        val owlIcon = NanoNotificationIconFactory.owlPersonIcon(context)
        val bubbleMetadata = NotificationCompat.BubbleMetadata.Builder(bubblePending, owlIcon)
            .setDesiredHeight(600)
            .setAutoExpandBubble(false)
            .setSuppressNotification(false)
            .build()

        val attachPending = NanoOwnNotificationChannels.buildRoutePendingIntent(
            context = context,
            requestCode = notifId + 0x300,
            route = "/automation/messages",
            extras = mapOf(
                "draftId" to draftId,
                "sender" to sender,
                "draftText" to effectiveDraft,
                "nano_action" to "open_composer",
            ),
        )

        val notification = NotificationCompat.Builder(
            context,
            NanoOwnNotificationChannels.DRAFT_CHANNEL_ID,
        )
            .setSmallIcon(R.drawable.ic_stat_nano_owl)
            .setColor(NANO_ACCENT_COLOR)
            .setLargeIcon(NanoNotificationIconFactory.owlAvatarBitmap(context))
            .setSubText("Nano AI")
            .setContentTitle("Nano AI · $sender")
            .setContentText(effectiveDraft)
            .setStyle(style)
            .setShortcutId(shortcutId)
            .setContentIntent(openPending)
            .setBubbleMetadata(bubbleMetadata)
            .addAction(replyAction)
            .addAction(R.drawable.ic_stat_nano_owl, "Adjuntar en Nano", attachPending)
            .setAutoCancel(true)
            .setOnlyAlertOnce(false)
            .setCategory(NotificationCompat.CATEGORY_MESSAGE)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setDefaults(NotificationCompat.DEFAULT_ALL)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .build()

        return try {
            NotificationManagerCompat.from(context).notify(notifId, notification)
            NanoOwlNotificationBadge.notifyPending("/automation/messages")
            true
        } catch (_: SecurityException) {
            false
        }
    }
}
