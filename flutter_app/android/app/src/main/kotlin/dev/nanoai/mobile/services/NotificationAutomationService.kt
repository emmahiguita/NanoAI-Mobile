package dev.nanoai.mobile.services

import android.app.Notification
import android.content.ComponentName
import android.content.Context
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import dev.nanoai.mobile.NanoApplication
import dev.nanoai.mobile.automation.AutomationRuntimeService
import dev.nanoai.mobile.automation.DurableInbox
import dev.nanoai.mobile.channels.AutomationBackgroundChannelHandler
import java.util.UUID

/**
 * Listener local de notificaciones Android: coordina únicamente el ciclo de vida
 * del servicio y delega admisión, serialización y envío de respuestas a módulos
 * especializados ([NotificationIngestionRouter], [NotificationPayloadMapper],
 * [NotificationReplyCoordinator]).
 */
class NotificationAutomationService : NotificationListenerService() {
    private lateinit var historyCapture: NotificationHistoryCapture
    private lateinit var ingestionRouter: NotificationIngestionRouter

    private val replyAttemptLedger by lazy(LazyThreadSafetyMode.SYNCHRONIZED) {
        val preferences = getSharedPreferences(REPLY_ATTEMPT_PREFS, Context.MODE_PRIVATE)
        ReplyAttemptLedger(
            readEntries = {
                preferences.getStringSet(REPLY_ATTEMPT_IDS, emptySet()).orEmpty().toSet()
            },
            writeEntries = { entries ->
                preferences.edit().putStringSet(REPLY_ATTEMPT_IDS, entries.toSet()).commit()
            },
        )
    }

    private val replyCoordinator by lazy(LazyThreadSafetyMode.SYNCHRONIZED) {
        NotificationReplyCoordinator(this, replyAttemptLedger)
    }

    override fun onCreate() {
        super.onCreate()
        historyCapture = NotificationHistoryCapture(this)
        ingestionRouter = NotificationIngestionRouter(this, packageName, historyCapture)
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
        NotificationAutomationBridge.service = this
        getSafeActiveNotifications()
            .filter { WhatsAppConversationNotificationClassifier.allows(it) }
            .forEach(historyCapture::capture)
        val pending = NanoApplication.from(this).durableInbox.pendingCount()
        NotificationEventTrace.lifecycle("connected", pending)
        if (pending > 0 && AutomationBackgroundChannelHandler.isBackgroundEnabled(this)) {
            AutomationRuntimeService.request(this, "nls_reconnect")
        }
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        NotificationAutomationBridge.service = null
        NotificationEventTrace.lifecycle("disconnected")
        try {
            requestRebind(ComponentName(this, NotificationAutomationService::class.java))
        } catch (e: Exception) {
            Log.w(TAG, "requestRebind safely caught: ${e.message}")
        }
    }

    override fun onDestroy() {
        historyCapture.close()
        if (NotificationAutomationBridge.service === this) {
            NotificationAutomationBridge.service = null
        }
        super.onDestroy()
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        super.onNotificationPosted(sbn)
        ingestionRouter.handlePosted(sbn)
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification?) {
        super.onNotificationRemoved(sbn)
        if (sbn == null) return
        val pkg = sbn.packageName ?: return
        if (pkg == packageName) return
        val key = sbn.key ?: return
        try {
            val eventId = DurableInbox.eventId(pkg, key, sbn.postTime)
            NanoApplication.from(this).durableInbox.complete(eventId)
        } catch (error: Exception) {
            Log.e(TAG, "Failed to remove event from inbox", error)
        }
    }

    /** Devuelve una instantánea acotada de notificaciones conversacionales activas. */
    fun snapshot(limit: Int = 30): List<Map<String, Any?>> =
        getSafeActiveNotifications()
            .asSequence()
            .filter { it.packageName != packageName }
            .filterNot { it.notification.flags and Notification.FLAG_GROUP_SUMMARY != 0 }
            .filter(WhatsAppConversationNotificationClassifier::allows)
            .sortedByDescending(StatusBarNotification::getPostTime)
            .take(limit.coerceIn(1, MAX_NOTIFICATIONS))
            .map { NotificationPayloadMapper.toMap(this, it) }
            .toList()

    /** Rehidrata una notificación activa por [key] para el drenado del inbox. */
    fun byKey(key: String): Map<String, Any?>? =
        getSafeActiveNotifications()
            .firstOrNull { it.key == key && WhatsAppConversationNotificationClassifier.allows(it) }
            ?.let { NotificationPayloadMapper.toMap(this, it) }

    /** Responde a la notificación [key] revalidando capacidad y contexto activos. */
    fun reply(
        key: String,
        text: String,
        expectedActionIndex: Int = -1,
        expectedRemoteInputKey: String = "",
        expectedContextFingerprint: String = "",
        expectedPostTime: Long = 0L,
        attemptNonce: String = UUID.randomUUID().toString(),
    ): ReplyResult = replyCoordinator.reply(
        activeNotifications = getSafeActiveNotifications(),
        key = key,
        text = text,
        expectedActionIndex = expectedActionIndex,
        expectedRemoteInputKey = expectedRemoteInputKey,
        expectedContextFingerprint = expectedContextFingerprint,
        expectedPostTime = expectedPostTime,
        attemptNonce = attemptNonce,
    )

    private fun getSafeActiveNotifications(): Array<StatusBarNotification> =
        try {
            activeNotifications ?: emptyArray()
        } catch (e: SecurityException) {
            Log.w(TAG, "SecurityException reading activeNotifications: ${e.message}")
            emptyArray()
        } catch (e: Exception) {
            Log.w(TAG, "Error reading activeNotifications: ${e.message}")
            emptyArray()
        }

    data class ReplyResult(val ok: Boolean, val code: String)

    private companion object {
        const val TAG = "NanoNotifications"
        const val REPLY_ATTEMPT_PREFS = "automation_reply_attempts_v1"
        const val REPLY_ATTEMPT_IDS = "attempt_ids"
        const val MAX_NOTIFICATIONS = 100
    }
}
