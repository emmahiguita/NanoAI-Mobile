package dev.nanoai.mobile.services

import android.app.Notification
import android.app.Notification.MessagingStyle
import android.app.Person
import android.app.RemoteInput
import android.content.Context
import android.os.Build
import android.service.notification.StatusBarNotification
import java.util.Locale

/**
 * Serializador de [StatusBarNotification] hacia el mapa consumido por Dart y
 * utilidades compartidas de inspección de capacidad de respuesta (`RemoteInput`).
 *
 * Responsabilidad única (SRP): extraer metadatos, adjuntos multimedia y huella
 * de contexto; delega el mapeo por mensaje a [NotificationMessageMapper].
 */
internal object NotificationPayloadMapper {
    const val MAX_FIELD_CHARS = 4_000

    /** Convierte una notificación activa en el mapa normalizado para Flutter. */
    fun toMap(context: Context, source: StatusBarNotification): Map<String, Any?> {
        val notification = source.notification
        val extras = notification.extras
        val conversationEvidence = WhatsAppConversationNotificationClassifier.inspect(source)
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
        val text = (
            extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
                ?: extras.getCharSequence(Notification.EXTRA_TEXT)
            )?.toString().orEmpty()

        val messages = MessagingStyle.Message.getMessagesFromBundleArray(
            extras.getParcelableArray(Notification.EXTRA_MESSAGES),
        )
        val lastMessage = messages.lastOrNull()
        val rawSender = lastMessage?.sender?.toString().orEmpty()
        val baseMessageText = lastMessage?.text?.toString()?.takeIf { it.isNotBlank() } ?: text

        val combinedLower = "$title $text $baseMessageText".lowercase(Locale.ROOT)
        val isViewOnce = combinedLower.contains("ver una sola vez") ||
            combinedLower.contains("view once") ||
            combinedLower.contains("1 foto") ||
            combinedLower.contains("1 video") ||
            combinedLower.contains("una sola vez") ||
            extras.getBoolean("android.viewOnce", false) ||
            extras.getBoolean("is_view_once", false)

        val latestMedia = NotificationMessageMedia.capture(
            context.cacheDir,
            context.contentResolver,
            source.packageName,
            lastMessage,
        )
        val messageText = appendMediaTags(baseMessageText, isViewOnce, latestMedia)
        val cleanedText = appendMediaTags(text, isViewOnce, latestMedia)

        val identity = NotificationReplyIdentity.from(source, lastMessage)
        val senderPerson = identity.senderPerson
        val senderUri = senderPerson?.uri.orEmpty()
        val subText = extras.getCharSequence(Notification.EXTRA_SUB_TEXT)?.toString().orEmpty()
        val userPerson = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            extras.getParcelable(Notification.EXTRA_MESSAGING_PERSON) as? Person
        } else {
            null
        }
        val isSelfMessage = if (lastMessage != null) {
            NotificationMessageMapper.isSelfSender(lastMessage.sender, senderPerson, userPerson)
        } else {
            NotificationMessageMapper.isSelfSender(rawSender, senderPerson, userPerson)
        }

        val reply = replyAction(notification)
        val remoteInputKey = reply?.remoteInputs
            ?.firstOrNull(RemoteInput::getAllowFreeFormInput)
            ?.resultKey
            .orEmpty()
        val replyActionIndex = if (reply == null) -1 else notification.actions?.indexOf(reply) ?: -1

        return mapOf(
            "key" to source.key,
            "package" to source.packageName,
            "title" to title.take(MAX_FIELD_CHARS),
            "text" to cleanedText.take(MAX_FIELD_CHARS),
            "messageText" to messageText.take(MAX_FIELD_CHARS),
            "messageTimestamp" to (lastMessage?.timestamp ?: 0L),
            "isTruncated" to (messageText.length > MAX_FIELD_CHARS || cleanedText.length > MAX_FIELD_CHARS),
            "isSelf" to isSelfMessage,
            "imagePath" to (latestMedia.image ?: ""),
            "videoPath" to (latestMedia.video ?: ""),
            "audioPath" to (latestMedia.audio ?: ""),
            "pdfPath" to (latestMedia.pdf ?: ""),
            "messages" to NotificationMessageMapper.mapMessages(
                context = context,
                source = source,
                messages = messages,
                lastMessage = lastMessage,
                latestMedia = latestMedia,
                finalSender = identity.sender,
                senderKey = identity.senderKey,
                senderUri = senderUri,
                userPerson = userPerson,
            ),
            "sender" to identity.sender.take(200),
            "senderKey" to identity.senderKey.take(200),
            "senderUri" to senderUri.take(500),
            "conversationTitle" to identity.conversationTitle.take(200),
            "conversationId" to identity.conversationId.take(200),
            "shortcutId" to identity.shortcutId.take(200),
            "locusId" to identity.locusId.take(200),
            "accountHint" to subText.take(200),
            "notificationCategory" to conversationEvidence.category,
            "hasMessagingStyle" to conversationEvidence.hasMessagingStyle,
            "isConversationEvent" to conversationEvidence.isConversationEvent,
            "isGroup" to identity.isGroup,
            "isViewOnce" to isViewOnce,
            "isSummary" to (notification.flags and Notification.FLAG_GROUP_SUMMARY != 0),
            "postTime" to source.postTime,
            "canReply" to (reply != null),
            "remoteInputKey" to remoteInputKey,
            "actionIndex" to replyActionIndex,
            "actions" to notification.actions.orEmpty().map { it.title?.toString().orEmpty() }.filter { it.isNotEmpty() },
            "ongoing" to source.isOngoing,
            "allowedDataTypes" to (reply?.remoteInputs?.flatMap { it.allowedDataTypes.orEmpty() } ?: emptyList<String>()),
        )
    }

    /** Primera acción de notificación que admite texto libre vía [RemoteInput]. */
    fun replyAction(notification: Notification): Notification.Action? =
        notification.actions?.firstOrNull { action -> textRemoteInputs(action).isNotEmpty() }

    /** Sólo `RemoteInput` de texto libre (excluye inputs exclusivamente binarios). */
    fun textRemoteInputs(action: Notification.Action): Array<RemoteInput> =
        action.remoteInputs?.filter(RemoteInput::getAllowFreeFormInput)?.toTypedArray() ?: emptyArray()

    /** Recomputa la huella de conversación sobre la notificación activa. */
    fun contextFingerprint(source: StatusBarNotification): String {
        val messages = MessagingStyle.Message.getMessagesFromBundleArray(
            source.notification.extras.getParcelableArray(Notification.EXTRA_MESSAGES),
        )
        return NotificationReplyIdentity.from(source, messages.lastOrNull()).fingerprint()
    }

    private fun appendMediaTags(
        base: String,
        isViewOnce: Boolean,
        media: NotificationMessageMedia,
    ): String {
        if (!isViewOnce) return media.appendTo(base)
        val tag = if (media.image != null) "[VerUnaVez: ${media.image}]" else "[VerUnaVez]"
        val withViewOnce = if (!base.contains("[VerUnaVez")) "$base\n$tag".trim() else base
        return media.copy(image = null).appendTo(withViewOnce)
    }
}
