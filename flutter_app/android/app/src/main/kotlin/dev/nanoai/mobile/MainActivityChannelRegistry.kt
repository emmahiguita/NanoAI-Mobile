package dev.nanoai.mobile

import android.content.Context
import android.content.Intent
import android.os.Handler
import dev.nanoai.mobile.channels.*
import dev.nanoai.mobile.services.NanoFlutterPanelHost
import dev.nanoai.mobile.services.NotificationAutomationBridge
import dev.nanoai.mobile.services.NotificationHistoryBridge
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import kotlinx.coroutines.CoroutineScope

/**
 * Registra y administra el ciclo de vida de los MethodChannel/EventChannel de [MainActivity].
 *
 * Responsabilidad única (SRP): canales base de sistema, permisos, notificaciones y
 * coordinación de limpieza, delegando inferencia/media/overlays en [MainActivityFeatureChannels].
 */
internal class MainActivityChannelRegistry(
    private val activity: MainActivity,
    private val runtimeScope: RuntimeScope,
    private val pathPolicy: SecurePathPolicy,
    private val downloadService: DownloadService,
    private val deviceMetricsProvider: DeviceMetricsProvider,
    private val ioScope: CoroutineScope,
    private val mainHandler: Handler,
    private val sinkToken: Any,
) {
    var navigationChannel: MethodChannel? = null
        private set

    private var contactsHandler: ContactsChannelHandler? = null
    private var deviceMetricsHandler: DeviceMetricsChannelHandler? = null
    private var runtimePermissions: RuntimePermissionCoordinator? = null
    private var devicePermissionsHandler: DevicePermissionsChannelHandler? = null
    private var browserCompatibilityHandler: BrowserCompatibilityChannelHandler? = null
    private var automationStoreHandler: AutomationStoreChannelHandler? = null
    private var gyroscopeChannel: NanoGyroscopeChannel? = null
    private var networkMeteredChannel: NetworkMeteredChannel? = null
    private var wifiAuditChannel: MethodChannel? = null
    private var privacyNetAuditChannel: MethodChannel? = null
    private var currentUiSink: EventChannel.EventSink? = null
    private val featureHandles = MainActivityFeatureChannels.FeatureHandles()

    /** Instala el canal SQLite de forma idempotente antes de inicializar plugins pesados. */
    fun registerAutomationStoreChannel(flutterEngine: FlutterEngine, context: Context) {
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        val handler = automationStoreHandler ?: AutomationStoreChannelHandler(
            context.applicationContext,
        ).also { automationStoreHandler = it }
        MethodChannel(
            messenger,
            AutomationStoreChannelHandler.CHANNEL_NAME,
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue(),
        ).setMethodCallHandler(handler)
    }

    /** Registra todos los canales de plataforma sobre [flutterEngine]. */
    fun registerAll(flutterEngine: FlutterEngine) {
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        UiEngineContextChannel.register(messenger)
        gyroscopeChannel?.close()
        gyroscopeChannel = NanoGyroscopeChannel(activity, mainHandler).also { it.register(messenger) }
        networkMeteredChannel?.close()
        networkMeteredChannel = NetworkMeteredChannel(activity, mainHandler).also { it.register(messenger) }
        registerAutomationStoreChannel(flutterEngine, activity)

        val permissions = runtimePermissions ?: RuntimePermissionCoordinator(activity).also {
            runtimePermissions = it
        }
        val contacts = ContactsChannelHandler(activity, ioScope).also { contactsHandler = it }
        MethodChannel(messenger, ContactsChannelHandler.CHANNEL_NAME).setMethodCallHandler(contacts)
        navigationChannel = MethodChannel(messenger, ChannelNames.NAVIGATION).also {
            it.setMethodCallHandler(NavigationChannelHandler(activity))
        }

        deviceMetricsHandler?.close()
        deviceMetricsHandler = DeviceMetricsChannelHandler(deviceMetricsProvider, mainHandler)
        MethodChannel(messenger, ChannelNames.DEVICE_METRICS)
            .setMethodCallHandler(deviceMetricsHandler)
        MethodChannel(messenger, ChannelNames.EXEC_BIN).setMethodCallHandler(
            ExecBinChannelHandler(
                activity = activity,
                filesDir = activity.filesDir,
                pathPolicy = pathPolicy,
                downloadService = downloadService,
                ioScope = ioScope,
                mainHandler = mainHandler,
                nativeSupervisor = runtimeScope.nativeSupervisor,
                onRequestStoragePermission = permissions::requestStorage,
            ),
        )
        MethodChannel(messenger, ChannelNames.PTY).setMethodCallHandler(PtyChannelHandler())
        MethodChannel(messenger, ChannelNames.RUNTIME).setMethodCallHandler(RuntimeChannelHandler())
        MethodChannel(messenger, ChannelNames.AGENT).setMethodCallHandler(AgentChannelHandler())
        wifiAuditChannel?.setMethodCallHandler(null)
        wifiAuditChannel = MethodChannel(messenger, WifiAuditChannelHandler.CHANNEL_NAME)
            .also { it.setMethodCallHandler(WifiAuditChannelHandler(activity)) }
        privacyNetAuditChannel?.setMethodCallHandler(null)
        privacyNetAuditChannel = MethodChannel(messenger, PrivacyNetAuditChannelHandler.CHANNEL_NAME)
            .also { it.setMethodCallHandler(PrivacyNetAuditChannelHandler(activity)) }

        registerNotificationChannels(messenger)
        devicePermissionsHandler?.close()
        devicePermissionsHandler = DevicePermissionsChannelHandler(
            activity,
            requestRuntimePermissions = { permissions.requestDefaults(it) },
            requestWifiAudit = { permissions.requestWifiAudit(it) },
        ).also {
            MethodChannel(messenger, ChannelNames.DEVICE_PERMISSIONS).setMethodCallHandler(it)
        }

        browserCompatibilityHandler?.close()
        browserCompatibilityHandler = BrowserCompatibilityChannelHandler(
            flutterEngine = flutterEngine,
            appContext = activity.applicationContext,
            requestWebMedia = permissions::requestWebMedia,
        )

        MainActivityFeatureChannels.register(
            activity, flutterEngine, runtimeScope, ioScope, mainHandler, featureHandles,
        )
    }

    private fun registerNotificationChannels(messenger: BinaryMessenger) {
        val notificationHandler = NotificationAutomationChannelHandler(activity)
        MethodChannel(messenger, ChannelNames.NOTIFICATIONS).setMethodCallHandler(notificationHandler)
        EventChannel(messenger, "com.nanoai/notification_events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    currentUiSink = events
                    NotificationAutomationBridge.setSink(sinkToken, events)
                }
                override fun onCancel(arguments: Any?) {
                    currentUiSink = null
                    NotificationAutomationBridge.clearSink(sinkToken)
                }
            },
        )
        EventChannel(messenger, "com.nanoai/notification_history_events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) =
                    NotificationHistoryBridge.attach(events)
                override fun onCancel(arguments: Any?) = NotificationHistoryBridge.attach(null)
            },
        )
        EventChannel(messenger, NotificationAutomationChannelHandler.CONFIRMATION_EVENTS_CHANNEL_NAME)
            .setStreamHandler(notificationHandler)
        MethodChannel(messenger, AutomationBackgroundChannelHandler.CHANNEL_NAME)
            .setMethodCallHandler(AutomationBackgroundChannelHandler(activity))
    }

    fun attachUiSink() { currentUiSink?.let { NotificationAutomationBridge.setSink(sinkToken, it) } }
    fun detachUiSink() = NotificationAutomationBridge.clearSink(sinkToken)
    fun onResume() = featureHandles.modelStorage?.onResume()

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (contactsHandler?.onActivityResult(requestCode, resultCode, data) == true) return
        if (featureHandles.media?.onActivityResult(requestCode, resultCode, data) == true) return
        featureHandles.modelStorage?.onActivityResult(requestCode, resultCode, data)
    }

    fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        if (contactsHandler?.onRequestPermissionsResult(requestCode, permissions, grantResults) == true) return
        if (featureHandles.media?.onRequestPermissionsResult(requestCode, grantResults) == true) return
        runtimePermissions?.onRequestPermissionsResult(requestCode, grantResults)
    }

    fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        NanoFlutterPanelHost.release(flutterEngine)
        featureHandles.pdfDocs?.close(); featureHandles.pdfDocs = null
        detachUiSink(); currentUiSink = null
        deviceMetricsHandler?.close(); deviceMetricsHandler = null
        browserCompatibilityHandler?.close(); browserCompatibilityHandler = null
        gyroscopeChannel?.close(); gyroscopeChannel = null
        networkMeteredChannel?.close(); networkMeteredChannel = null
        wifiAuditChannel?.setMethodCallHandler(null); wifiAuditChannel = null
        privacyNetAuditChannel?.setMethodCallHandler(null); privacyNetAuditChannel = null
        featureHandles.whatsAppBackup?.unregister(); featureHandles.whatsAppBackup = null
    }

    fun disposeAll() {
        navigationChannel?.setMethodCallHandler(null); navigationChannel = null
        wifiAuditChannel?.setMethodCallHandler(null); wifiAuditChannel = null
        privacyNetAuditChannel?.setMethodCallHandler(null); privacyNetAuditChannel = null
        detachUiSink(); currentUiSink = null; automationStoreHandler = null
        featureHandles.disposeAll()
        networkMeteredChannel?.close(); networkMeteredChannel = null
        deviceMetricsHandler?.close(); deviceMetricsHandler = null
        browserCompatibilityHandler?.close(); browserCompatibilityHandler = null
        devicePermissionsHandler?.close(); devicePermissionsHandler = null
        runtimePermissions?.close(); runtimePermissions = null
    }
}
