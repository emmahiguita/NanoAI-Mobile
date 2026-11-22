package dev.nanoai.mobile.services

import android.app.Notification
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.service.notification.StatusBarNotification
import android.util.Log
import dev.nanoai.mobile.NanoApplication
import dev.nanoai.mobile.automation.AutomationRuntimeService
import dev.nanoai.mobile.channels.AutomationBackgroundChannelHandler
import dev.nanoai.mobile.notifications.NanoIncomingNotificationMirror
import dev.nanoai.mobile.services.whatsapp.OutboundEchoFilter

/**
 * Router de admisión, persistencia en `DurableInbox` y despacho al engine
 * Flutter (EventChannel UI o runtime headless en segundo plano).
 *
 * Responsabilidad única (SRP): filtrar ecos/resúmenes, capturar historial
 * local y decidir si el evento despierta el pipeline de automatización.
 */
internal class NotificationIngestionRouter(
    private val context: Context,
    private val ownPackageName: String,
    private val historyCapture: NotificationHistoryCapture,
) {
    private val mainHandler = Handler(Looper.getMainLooper())

    companion object {
        private const val TAG = "NanoNotifications"
        private val CONVERSATIONAL_PACKAGES = setOf(
            "com.whatsapp",
            "com.whatsapp.w4b",
            "com.telegram.messenger",
            "org.telegram.messenger",
        )
        private val DEFAULT_ELIGIBLE_PACKAGES = setOf(
            "com.whatsapp",
            "com.whatsapp.w4b",
            "org.telegram.messenger",
            "com.telegram.messenger",
            "org.telegram.plus",
            "com.instagram.android",
        )
    }

    /** Procesa una notificación entrante aplicando filtros de admisión y enrutado. */
    fun handlePosted(sbn: StatusBarNotification?) {
        if (sbn == null || sbn.packageName == ownPackageName) return
        val conversationalPackage = sbn.packageName in CONVERSATIONAL_PACKAGES
        if (sbn.notification.flags and Notification.FLAG_GROUP_SUMMARY != 0) {
            if (conversationalPackage) {
                NotificationEventTrace.event("admission", sbn.packageName, sbn.postTime, "rejected", "group_summary")
            }
            return
        }

        val conversationEvidence = WhatsAppConversationNotificationClassifier.inspect(sbn)
        val traceEvent = conversationalPackage || conversationEvidence.applies
        if (traceEvent) {
            NotificationEventTrace.event(
                "callback",
                sbn.packageName,
                sbn.postTime,
                "received",
                "conversation=${conversationEvidence.isConversationEvent}",
            )
        }
        if (conversationEvidence.applies && !conversationEvidence.isConversationEvent) {
            NotificationEventTrace.event("admission", sbn.packageName, sbn.postTime, "rejected", conversationEvidence.reason)
            Log.d(TAG, "Conversation event rejected: ${conversationEvidence.reason}")
            return
        }

        if ((conversationalPackage || conversationEvidence.applies) && OutboundEchoFilter.isEcho(sbn)) {
            if (traceEvent) {
                NotificationEventTrace.event("admission", sbn.packageName, sbn.postTime, "rejected", "outbound_echo")
            }
            Log.i(TAG, "Suppressed outbound WhatsApp/Telegram echo for ${sbn.packageName}")
            return
        }

        historyCapture.capture(sbn)
        if (conversationalPackage || conversationEvidence.isConversationEvent) {
            runCatching {
                NanoIncomingNotificationMirror.mirrorIfEnabled(context, NotificationPayloadMapper.toMap(context, sbn))
            }
        }

        val sink = NotificationAutomationBridge.notificationEventsSink
        val backgroundEnabled = AutomationBackgroundChannelHandler.isBackgroundEnabled(context)
        if (sink == null && !backgroundEnabled) {
            if (traceEvent) {
                NotificationEventTrace.event("admission", sbn.packageName, sbn.postTime, "rejected", "background_disabled")
            }
            return
        }
        if (sink == null && !isPackageEligible(sbn.packageName)) {
            if (traceEvent) {
                NotificationEventTrace.event("admission", sbn.packageName, sbn.postTime, "rejected", "package_not_eligible")
            }
            Log.d(TAG, "Skipping background wake for non-automated package: ${sbn.packageName}")
            return
        }

        try {
            NanoApplication.from(context).durableInbox.insert(sbn.packageName, sbn.key, sbn.postTime)
            if (traceEvent) {
                NotificationEventTrace.event(
                    "durable_inbox",
                    sbn.packageName,
                    sbn.postTime,
                    "stored",
                    if (sink == null) "route=background" else "route=ui",
                )
            }
        } catch (error: Exception) {
            if (traceEvent) {
                NotificationEventTrace.event("durable_inbox", sbn.packageName, sbn.postTime, "failed", error.javaClass.simpleName)
            }
            Log.e(TAG, "Inbox persistence failed; delivery deferred", error)
            return
        }

        dispatchToFlutterOrBackground(sbn, sink != null, traceEvent)
    }

    private fun dispatchToFlutterOrBackground(
        sbn: StatusBarNotification,
        hasSink: Boolean,
        traceEvent: Boolean,
    ) {
        if (!hasSink) {
            if (traceEvent) NotificationEventTrace.event("background_runtime", sbn.packageName, sbn.postTime, "requested")
            AutomationRuntimeService.request(context)
            return
        }
        mainHandler.post {
            try {
                val currentSink = NotificationAutomationBridge.notificationEventsSink
                if (currentSink != null) {
                    currentSink.success(NotificationPayloadMapper.toMap(context, sbn))
                    if (traceEvent) NotificationEventTrace.event("event_channel", sbn.packageName, sbn.postTime, "submitted")
                } else {
                    if (traceEvent) NotificationEventTrace.event("event_channel", sbn.packageName, sbn.postTime, "sink_missing")
                    AutomationRuntimeService.request(context)
                }
            } catch (e: Exception) {
                if (traceEvent) NotificationEventTrace.event("event_channel", sbn.packageName, sbn.postTime, "failed", e.javaClass.simpleName)
                Log.e(TAG, "Event delivery via sink failed; requesting background runtime", e)
                AutomationRuntimeService.request(context)
            }
        }
    }

    private fun isPackageEligible(pkg: String): Boolean {
        return try {
            val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val raw = prefs.getString("flutter.automation.eligible_packages", null)
            when {
                raw == null -> pkg in DEFAULT_ELIGIBLE_PACKAGES
                raw == "*" || raw.contains("*") -> true
                else -> pkg in raw.split(",").map { it.trim() }.filter { it.isNotEmpty() }.toSet()
            }
        } catch (_: Exception) {
            pkg in DEFAULT_ELIGIBLE_PACKAGES
        }
    }
}
