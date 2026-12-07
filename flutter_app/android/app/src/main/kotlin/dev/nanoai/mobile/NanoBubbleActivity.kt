package dev.nanoai.mobile

import android.content.Context
import android.content.Intent
import dev.nanoai.mobile.channels.AutomationStoreChannelHandler
import dev.nanoai.mobile.channels.AutomationBackgroundChannelHandler
import dev.nanoai.mobile.channels.ChannelNames
import dev.nanoai.mobile.channels.ContactsChannelHandler
import dev.nanoai.mobile.channels.NotificationAutomationChannelHandler
import dev.nanoai.mobile.services.NotificationAutomationBridge
import dev.nanoai.mobile.services.NotificationHistoryBridge
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel

/**
 * QUÉ HACE: Aloja la interfaz interactiva del chat de Nano AI dentro de la ventana
 * o burbuja flotante del sistema (Notification.BubbleMetadata / Ventana Flotante).
 * CÓMO FUNCIONA: Inicializa una instancia autónoma y fluida de FlutterEngine configurando
 * los canales de almacenamiento de mensajes, historial y notificaciones.
 * POR QUÉ: Evita que la superficie de la ventana flotante quede en blanco por conflictos
 * con MainActivity y permite responder y visualizar el chat inmediatamente (< 95 líneas).
 */
class NanoBubbleActivity : FlutterActivity() {

    private val bubbleSinkToken = Any()
    private val bubbleIoScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    override fun provideFlutterEngine(context: Context): FlutterEngine? = null

    override fun getInitialRoute(): String =
        sanitizeBubbleRoute(intent?.getStringExtra(EXTRA_ROUTE))

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(
            messenger,
            AutomationStoreChannelHandler.CHANNEL_NAME,
            io.flutter.plugin.common.StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue(),
        ).setMethodCallHandler(AutomationStoreChannelHandler(applicationContext))

        val contacts = ContactsChannelHandler(this, bubbleIoScope)
        MethodChannel(messenger, ContactsChannelHandler.CHANNEL_NAME).setMethodCallHandler(contacts)

        val notificationHandler = NotificationAutomationChannelHandler(this)
        MethodChannel(messenger, ChannelNames.NOTIFICATIONS).setMethodCallHandler(notificationHandler)

        MethodChannel(messenger, AutomationBackgroundChannelHandler.CHANNEL_NAME)
            .setMethodCallHandler(AutomationBackgroundChannelHandler(this))

        EventChannel(messenger, "com.nanoai/notification_events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    NotificationAutomationBridge.setSink(bubbleSinkToken, events)
                }
                override fun onCancel(arguments: Any?) {
                    NotificationAutomationBridge.clearSink(bubbleSinkToken)
                }
            },
        )

        EventChannel(messenger, "com.nanoai/notification_history_events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    NotificationHistoryBridge.attach(events)
                }
                override fun onCancel(arguments: Any?) {
                    NotificationHistoryBridge.attach(null)
                }
            },
        )
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        flutterEngine?.navigationChannel?.pushRoute(sanitizeBubbleRoute(intent.getStringExtra(EXTRA_ROUTE)))
    }

    override fun onDestroy() {
        NotificationAutomationBridge.clearSink(bubbleSinkToken)
        NotificationHistoryBridge.attach(null)
        bubbleIoScope.cancel()
        super.onDestroy()
    }

    private fun sanitizeBubbleRoute(raw: String?): String {
        val candidate = raw?.trim().orEmpty()
        if (candidate.startsWith("/automation/messages") || candidate.startsWith("/chat")) {
            return candidate
        }
        return DEFAULT_BUBBLE_ROUTE
    }

    companion object {
        const val EXTRA_ROUTE = "route"
        const val DEFAULT_BUBBLE_ROUTE = "/automation/messages"
    }
}
