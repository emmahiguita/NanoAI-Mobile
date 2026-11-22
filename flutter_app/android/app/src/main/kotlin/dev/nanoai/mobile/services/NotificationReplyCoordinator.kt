package dev.nanoai.mobile.services

import android.app.RemoteInput
import android.content.Context
import android.service.notification.StatusBarNotification
import android.util.Log
import dev.nanoai.mobile.services.whatsapp.OutboundEchoFilter

/**
 * Coordinador de respuestas vía `RemoteInput` con revalidación estricta de
 * contexto (`CONTEXT_CHANGED`) y reserva idempotente en [ReplyAttemptLedger].
 *
 * Responsabilidad única (SRP): garantizar que una respuesta nunca se envíe a
 * una conversación distinta si la notificación cambió bajo la misma `key`.
 */
internal class NotificationReplyCoordinator(
    private val context: Context,
    private val ledger: ReplyAttemptLedger,
) {
    companion object {
        private const val TAG = "NanoNotifications"
        private const val MAX_REPLY_CHARS = 2_000
    }

    /** Valida la capacidad activa y ejecuta el envío único vía [RemoteInputReplySender]. */
    fun reply(
        activeNotifications: Array<StatusBarNotification>,
        key: String,
        text: String,
        expectedActionIndex: Int,
        expectedRemoteInputKey: String,
        expectedContextFingerprint: String,
        expectedPostTime: Long,
        attemptNonce: String,
    ): NotificationAutomationService.ReplyResult {
        val cleanText = text.trim()
        if (cleanText.isEmpty() || cleanText.length > MAX_REPLY_CHARS) {
            return NotificationAutomationService.ReplyResult(false, "INVALID_TEXT")
        }
        val source = activeNotifications.firstOrNull { it.key == key }
            ?: return NotificationAutomationService.ReplyResult(false, "NOTIFICATION_GONE")

        val notification = source.notification
        val action = NotificationPayloadMapper.replyAction(notification)
            ?: return NotificationAutomationService.ReplyResult(false, "REPLY_UNAVAILABLE")
        val remoteInputs = NotificationPayloadMapper.textRemoteInputs(action)
        if (remoteInputs.isEmpty()) {
            return NotificationAutomationService.ReplyResult(false, "REPLY_UNAVAILABLE")
        }

        val currentFingerprint = NotificationPayloadMapper.contextFingerprint(source)
        if (expectedContextFingerprint.isNotEmpty() &&
            currentFingerprint != expectedContextFingerprint
        ) {
            return NotificationAutomationService.ReplyResult(false, "CONTEXT_CHANGED")
        }
        if (expectedContextFingerprint.isEmpty() &&
            expectedPostTime > 0L &&
            source.postTime != expectedPostTime
        ) {
            return NotificationAutomationService.ReplyResult(false, "CONTEXT_CHANGED")
        }

        val currentActionIndex = notification.actions?.indexOf(action) ?: -1
        if (expectedActionIndex >= 0 && currentActionIndex != expectedActionIndex) {
            return NotificationAutomationService.ReplyResult(false, "CONTEXT_CHANGED")
        }
        val currentRemoteInputKey = remoteInputs
            .firstOrNull(RemoteInput::getAllowFreeFormInput)
            ?.resultKey
            .orEmpty()
        if (expectedRemoteInputKey.isNotEmpty() &&
            currentRemoteInputKey != expectedRemoteInputKey
        ) {
            return NotificationAutomationService.ReplyResult(false, "CONTEXT_CHANGED")
        }

        val attemptId = replyAttemptId(
            notificationKey = source.key,
            notificationRevision = source.postTime,
            actionIndex = currentActionIndex,
            remoteInputKey = currentRemoteInputKey,
            contextFingerprint = currentFingerprint,
            attemptNonce = attemptNonce,
        )
        when (ledger.reserve(attemptId)) {
            ReplyAttemptLedger.Reservation.DUPLICATE -> {
                Log.i(TAG, "Duplicate RemoteInput dispatch suppressed")
                return NotificationAutomationService.ReplyResult(false, "DUPLICATE_SUPPRESSED")
            }
            ReplyAttemptLedger.Reservation.PERSISTENCE_FAILED -> {
                Log.e(TAG, "Reply idempotency reservation unavailable; dispatch blocked")
                return NotificationAutomationService.ReplyResult(false, "REPLY_GUARD_UNAVAILABLE")
            }
            ReplyAttemptLedger.Reservation.RESERVED -> Unit
        }

        val dispatch = RemoteInputReplySender.send(context, action, cleanText)
        if (dispatch.ok) {
            OutboundEchoFilter.recordOutbound(cleanText)
        } else {
            ledger.release(attemptId)
        }
        return NotificationAutomationService.ReplyResult(dispatch.ok, dispatch.code)
    }
}
