package dev.nanoai.mobile.services

import dev.nanoai.mobile.automation.AutomationRuntimeService
import io.flutter.plugin.common.EventChannel

/**
 * Puente singleton entre [NotificationAutomationService] y los engines Flutter
 * (UI o headless).
 *
 * Garantiza un único consumidor activo del EventChannel: si la UI toma el sink,
 * el runtime headless se retira automáticamente.
 */
object NotificationAutomationBridge {
    @Volatile
    var service: NotificationAutomationService? = null

    /** Sink del EventChannel de eventos en vivo (`null` = nadie escuchando). */
    @Volatile
    var notificationEventsSink: EventChannel.EventSink? = null

    private val lock = Any()

    @Volatile
    private var sinkOwner: Any? = null

    /** Asigna [sink] al [owner] actual y retira el runtime headless si otro engine lo poseía. */
    fun setSink(owner: Any, sink: EventChannel.EventSink?) {
        val replaced = synchronized(lock) {
            val previous = sinkOwner
            sinkOwner = owner
            notificationEventsSink = sink
            previous
        }
        if (replaced !== owner && replaced != null) {
            AutomationRuntimeService.onUiEngineAttached()
        }
    }

    /** Libera el sink solo si pertenece al [owner] indicado. */
    fun clearSink(owner: Any) {
        synchronized(lock) {
            if (sinkOwner === owner) {
                sinkOwner = null
                notificationEventsSink = null
            }
        }
    }
}
