package dev.nanoai.mobile.channels

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import dev.nanoai.mobile.notifications.NanoGovernanceConfirmationPresenter
import dev.nanoai.mobile.notifications.NanoNotificationActionHandler
import dev.nanoai.mobile.notifications.NanoOwnNotificationChannels
import dev.nanoai.mobile.notifications.NanoOwnNotificationsPresenter
import dev.nanoai.mobile.services.NanoOwlNotificationBadge
import dev.nanoai.mobile.services.NotificationAutomationBridge
import dev.nanoai.mobile.services.dismissMessagingNotification
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

/**
 * QUÉ HACE: Puente Flutter ↔ NotificationListenerService y notificaciones propias de Nano.
 * CÓMO FUNCIONA: Sirve tanto al engine de la UI (MainActivity) como al engine headless
 * (AutomationRuntimeService) y delega la cola en `NotificationInboxChannelHelper` y los
 * avisos propios en `NanoOwnNotificationsPresenter`.
 * POR QUÉ: Mantiene el handler por debajo de 200 líneas con responsabilidades separadas.
 */
class NotificationAutomationChannelHandler(
    private val context: Context,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val CHANNEL_NAME = "com.nanoai/notifications"
        const val CONFIRMATION_EVENTS_CHANNEL_NAME = "com.nanoai/automation_confirmation_events"
        const val ACTION_CONFIRM_AUTOMATION = NanoOwnNotificationChannels.ACTION_CONFIRM_AUTOMATION
        const val ACTION_CANCEL_AUTOMATION = NanoOwnNotificationChannels.ACTION_CANCEL_AUTOMATION

        @Volatile
        private var confirmationEventsSink: EventChannel.EventSink? = null

        fun emitConfirmationAction(action: String): Boolean {
            val sink = confirmationEventsSink ?: return false
            sink.success(action)
            return true
        }

        fun dismissConfirmation(context: Context) {
            NotificationManagerCompat.from(context)
                .cancel(NanoOwnNotificationChannels.CONFIRMATION_NOTIFICATION_ID)
            NanoOwlNotificationBadge.clear()
        }

        val CAPABILITIES = listOf(
            "notification-read",
            "notification-reply",
            "automation-confirmation-alert",
            "nano-smart-draft-notice",
        )
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> result.success(
                mapOf(
                    "accessGranted" to NotificationManagerCompat
                        .getEnabledListenerPackages(context)
                        .contains(context.packageName),
                    "connected" to (NotificationAutomationBridge.service != null),
                    "postNotificationsGranted" to NanoOwnNotificationChannels.canPostNotifications(context),
                ),
            )
            "completeEvent" -> NotificationInboxChannelHelper.completeEvent(context, call, result)
            "claimInbox" -> NotificationInboxChannelHelper.claimInbox(context, call, result)
            "cleanupInbox" -> NotificationInboxChannelHelper.cleanupInbox(context, call, result)
            "requestAccess" -> {
                val opened = openSystemSettings(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS) ||
                    openSystemSettings(Settings.ACTION_SETTINGS)
                result.success(opened)
            }
            "list" -> {
                val limit = call.argument<Number>("limit")?.toInt() ?: 30
                result.success(NotificationAutomationBridge.service?.snapshot(limit) ?: emptyList<Any>())
            }
            "dismiss" -> {
                val key = call.argument<String>("key").orEmpty()
                val service = NotificationAutomationBridge.service
                result.success(key.isNotBlank() && service?.dismissMessagingNotification(key) == true)
            }
            "showAutomationConfirmation" ->
                result.success(NanoGovernanceConfirmationPresenter.show(context))
            "dismissAutomationConfirmation" -> {
                dismissConfirmation(context)
                result.success(true)
            }
            "notifyRuleEvent" -> {
                val title = call.argument<String>("title").orEmpty()
                val body = call.argument<String>("body").orEmpty()
                val route = call.argument<String>("route") ?: "/automation/messages"
                result.success(NanoOwnNotificationsPresenter.notifyRuleEvent(context, title, body, route))
            }
            "notifyDraftReady" -> {
                @Suppress("UNCHECKED_CAST")
                val args = (call.arguments as? Map<String, Any?>) ?: emptyMap()
                result.success(NanoOwnNotificationsPresenter.notifyDraftReady(context, args))
            }
            "notifyPromotionReady" -> {
                @Suppress("UNCHECKED_CAST")
                val args = (call.arguments as? Map<String, Any?>) ?: emptyMap()
                result.success(dev.nanoai.mobile.notifications.NanoPromoNotificationPresenter.show(context, args))
            }
            "reply" -> handleReply(call, result)
            else -> result.notImplemented()
        }
    }

    private fun handleReply(call: MethodCall, result: MethodChannel.Result) {
        val key = call.argument<String>("key")
        val text = call.argument<String>("text")
        if (call.argument<Boolean>("confirmed") != true) {
            result.error("CONFIRMATION_REQUIRED", "la respuesta requiere confirmación", null)
            return
        }
        if (key.isNullOrBlank() || text.isNullOrBlank()) {
            result.error("BAD_ARG", "key y text requeridos", null)
            return
        }
        val service = NotificationAutomationBridge.service ?: run {
            result.error("LISTENER_UNAVAILABLE", "listener no conectado", null)
            return
        }
        val attemptNonce = call.argument<String>("attemptNonce")
            ?.takeIf { it.length in 8..80 && it.all { c -> c.isLetterOrDigit() || c == '-' || c == '_' } }
            ?: UUID.randomUUID().toString()
        val reply = service.reply(
            key,
            text,
            expectedActionIndex = call.argument<Number>("actionIndex")?.toInt() ?: -1,
            expectedRemoteInputKey = call.argument<String>("remoteInputKey").orEmpty(),
            expectedContextFingerprint = call.argument<String>("contextFingerprint").orEmpty(),
            expectedPostTime = call.argument<Number>("postTime")?.toLong() ?: 0L,
            attemptNonce = attemptNonce,
        )
        result.success(mapOf("ok" to reply.ok, "code" to reply.code))
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        confirmationEventsSink = events
    }

    override fun onCancel(arguments: Any?) {
        confirmationEventsSink = null
    }

    private fun openSystemSettings(action: String): Boolean =
        try {
            val intent = Intent(action)
            if (context !is Activity) intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(intent)
            true
        } catch (_: android.content.ActivityNotFoundException) {
            false
        }
}

/** Receptor registrado en AndroidManifest; delega en NanoNotificationActionHandler. */
class AutomationConfirmationActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        NanoNotificationActionHandler.handle(context, intent)
    }
}
