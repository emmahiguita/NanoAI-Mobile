package dev.nanoai.mobile.services

import android.app.Notification
import android.app.Person
import android.os.Build
import android.service.notification.StatusBarNotification

/** Evidencia compartida por la captura y la validación de RemoteInput. */
internal data class NotificationReplyIdentity(
    val conversationId: String,
    val shortcutId: String,
    val locusId: String,
    val senderPerson: Person?,
    val senderKey: String,
    val conversationTitle: String,
    val sender: String,
    val isGroup: Boolean,
) {
    /** Replica el contrato Dart y el límite de los campos enviados por el canal. */
    fun fingerprint(): String = listOf(
        conversationId.take(200),
        shortcutId.take(200),
        locusId.take(200),
        senderKey.take(200),
        conversationTitle.take(200),
        sender.take(200).trim(),
        if (isGroup) "group" else "direct",
    ).joinToString(separator = "\u0000")

    companion object {
        /** Lee las mismas señales del contenedor y del último mensaje en ambas rutas. */
        fun from(
            source: StatusBarNotification,
            lastMessage: Notification.MessagingStyle.Message?,
        ): NotificationReplyIdentity {
            val notification = source.notification
            val extras = notification.extras
            val rawConvTitle = extras
                .getCharSequence(Notification.EXTRA_CONVERSATION_TITLE)
                ?.toString().orEmpty().trim()
            val conversationId = extras.getString("android.conversationId").orEmpty()
            val shortcutId = notification.shortcutId.orEmpty()
            val rawTitle = extras.getCharSequence(Notification.EXTRA_TITLE)
                ?.toString().orEmpty().trim()

            var extractedGroupTitle = ""
            var extractedSender = lastMessage?.sender?.toString().orEmpty().trim()

            if (rawConvTitle.isNotEmpty()) {
                extractedGroupTitle = rawConvTitle
            } else if (rawTitle.contains(" @ ")) {
                val parts = rawTitle.split(" @ ", limit = 2)
                if (parts.size == 2) {
                    if (extractedSender.isEmpty()) {
                        extractedSender = parts[0].trim()
                    }
                    extractedGroupTitle = parts[1].trim()
                }
            }

            // Limpiar sufijos de recuento de mensajes como "(2 mensajes)", "(3 nuevos)", etc.
            if (extractedGroupTitle.isNotEmpty()) {
                extractedGroupTitle = extractedGroupTitle.replace(Regex("""\s*\(\d+[^)]*\)"""), "").trim()
            }

            val isGroup = extras.getBoolean(
                Notification.EXTRA_IS_GROUP_CONVERSATION,
                false,
            ) || extractedGroupTitle.isNotEmpty() ||
                conversationId.contains("@g.us") ||
                shortcutId.contains("@g.us") ||
                source.key.contains("@g.us") ||
                (source.tag?.contains("@g.us") == true) ||
                rawTitle.contains(" @ ")

            // Si es grupo y aún no tenemos título pero el title general no es el remitente
            if (isGroup && extractedGroupTitle.isEmpty() && rawTitle.isNotEmpty() && rawTitle != extractedSender) {
                extractedGroupTitle = rawTitle.replace(Regex("""\s*\(\d+[^)]*\)"""), "").trim()
            }

            val conversationTitle = extractedGroupTitle
            val finalSender = if (extractedSender.isNotEmpty()) {
                extractedSender
            } else if (!isGroup && rawTitle.isNotEmpty()) {
                rawTitle
            } else {
                ""
            }

            val senderPerson = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                lastMessage?.senderPerson
            } else {
                null
            }
            val senderKey = senderPerson?.key.orEmpty()
            val locusId = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                notification.locusId?.id.orEmpty()
            } else {
                ""
            }
            return NotificationReplyIdentity(
                conversationId, shortcutId, locusId, senderPerson, senderKey,
                conversationTitle, finalSender, isGroup,
            )
        }
    }
}
