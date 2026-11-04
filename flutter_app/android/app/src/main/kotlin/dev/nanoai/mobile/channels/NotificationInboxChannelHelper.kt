package dev.nanoai.mobile.channels

import android.content.Context
import dev.nanoai.mobile.NanoApplication
import dev.nanoai.mobile.automation.DurableInbox
import dev.nanoai.mobile.services.NotificationAutomationBridge
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * QUÉ HACE: Gestiona las operaciones de cola durable (`completeEvent`, `claimInbox`,
 * `cleanupInbox`) del canal `com.nanoai/notifications`.
 * CÓMO FUNCIONA: Rehidrata los eventos reclamados en `DurableInbox` contra las
 * notificaciones activas en `NotificationAutomationBridge.service`.
 * POR QUÉ: Extrae la gestión de `DurableInbox` para mantener
 * `NotificationAutomationChannelHandler.kt` por debajo de 200 líneas.
 */
internal object NotificationInboxChannelHelper {
    fun completeEvent(context: Context, call: MethodCall, result: MethodChannel.Result) {
        val eventId = call.argument<String>("eventId")
        val resolvedId = if (!eventId.isNullOrEmpty()) {
            eventId
        } else {
            val pkg = call.argument<String>("package").orEmpty()
            val key = call.argument<String>("key").orEmpty()
            val time = call.argument<Number>("postTime")?.toLong()
            if (pkg.isEmpty() || key.isEmpty() || time == null) {
                result.error("BAD_ARG", "Event identity required", null)
                return
            }
            DurableInbox.eventId(pkg, key, time)
        }
        try {
            NanoApplication.from(context).durableInbox.complete(resolvedId)
            result.success(true)
        } catch (error: Exception) {
            result.error("INBOX_WRITE_FAILED", error.message, null)
        }
    }

    fun claimInbox(context: Context, call: MethodCall, result: MethodChannel.Result) {
        val limit = call.argument<Number>("limit")?.toInt() ?: 30
        val staleClaimMs = call.argument<Number>("staleClaimMs")?.toLong() ?: 30_000L
        try {
            val inbox = NanoApplication.from(context).durableInbox
            val service = NotificationAutomationBridge.service
            val rehydrated = mutableListOf<Map<String, Any?>>()
            for (entry in inbox.claim(limit, staleClaimMs)) {
                val payload = service?.byKey(entry.notificationKey)
                if (payload != null) {
                    rehydrated.add(payload + mapOf("inboxEventId" to entry.eventId))
                } else {
                    inbox.complete(entry.eventId)
                }
            }
            result.success(rehydrated)
        } catch (error: Exception) {
            result.error("INBOX_CLAIM_FAILED", error.message, null)
        }
    }

    fun cleanupInbox(context: Context, call: MethodCall, result: MethodChannel.Result) {
        val maxAgeMs = call.argument<Number>("maxAgeMs")?.toLong() ?: 86_400_000L
        try {
            result.success(NanoApplication.from(context).durableInbox.cleanup(maxAgeMs))
        } catch (error: Exception) {
            result.error("INBOX_CLEANUP_FAILED", error.message, null)
        }
    }
}
