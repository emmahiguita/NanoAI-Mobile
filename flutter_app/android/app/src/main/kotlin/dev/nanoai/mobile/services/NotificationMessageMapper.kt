package dev.nanoai.mobile.services

import android.app.Notification.MessagingStyle
import android.app.Person
import android.content.Context
import android.os.Build
import android.service.notification.StatusBarNotification
import java.util.Locale

/**
 * Mapeo de mensajes individuales `MessagingStyle` y detección de remitente propio
 * (`isSelfSender`) compartida entre el resumen de notificación y cada evento.
 */
internal object NotificationMessageMapper {

    /** Serializa cada [MessagingStyle.Message] preservando su propia URI multimedia. */
    fun mapMessages(
        context: Context,
        source: StatusBarNotification,
        messages: List<MessagingStyle.Message>,
        lastMessage: MessagingStyle.Message?,
        latestMedia: NotificationMessageMedia,
        finalSender: String,
        senderKey: String,
        senderUri: String,
        userPerson: Person?,
    ): List<Map<String, Any?>> = messages.map { message ->
        val person = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) message.senderPerson else null
        val media = if (message === lastMessage) latestMedia else {
            NotificationMessageMedia.capture(
                context.cacheDir,
                context.contentResolver,
                source.packageName,
                message,
            )
        }
        val mText = media.appendTo(message.text?.toString().orEmpty())
        mapOf(
            "messageText" to mText.take(NotificationPayloadMapper.MAX_FIELD_CHARS),
            "text" to mText.take(NotificationPayloadMapper.MAX_FIELD_CHARS),
            "messageTimestamp" to message.timestamp,
            "mediaMimeType" to message.dataMimeType.orEmpty(),
            "isTruncated" to (mText.length > NotificationPayloadMapper.MAX_FIELD_CHARS),
            "sender" to (message.sender?.toString()?.takeIf { it.isNotBlank() } ?: finalSender).take(200),
            "senderKey" to (person?.key?.takeIf { it.isNotBlank() } ?: senderKey).take(200),
            "senderUri" to (person?.uri?.takeIf { it.isNotBlank() } ?: senderUri).take(500),
            "isSelf" to isSelfSender(message.sender, person, userPerson),
            "imagePath" to (media.image ?: ""),
            "videoPath" to (media.video ?: ""),
            "audioPath" to (media.audio ?: ""),
            "pdfPath" to (media.pdf ?: ""),
        )
    }

    /** Determina si el remitente corresponde al usuario dueño del dispositivo. */
    fun isSelfSender(senderStr: CharSequence?, person: Any?, userPerson: Any?): Boolean {
        if (senderStr == null || senderStr.isBlank()) return true
        val clean = senderStr.trim().toString().lowercase(Locale.ROOT)
        if (clean in setOf("tú", "tu", "you", "yo", "me", "moi", "io", "eu", "ich")) return true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val p = person as? Person
            val up = userPerson as? Person
            if (p != null) {
                if (p.key == "self") return true
                if (up != null &&
                    ((p.key != null && p.key == up.key) ||
                        (p.name != null && p.name == up.name) ||
                        (p.uri != null && p.uri == up.uri))
                ) {
                    return true
                }
            }
            if (up?.name != null && clean == up.name.toString().trim().lowercase(Locale.ROOT)) {
                return true
            }
        }
        return false
    }
}
