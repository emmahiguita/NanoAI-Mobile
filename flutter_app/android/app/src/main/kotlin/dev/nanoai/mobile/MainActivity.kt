package dev.nanoai.mobile

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import com.ryanheise.audioservice.AudioServiceActivity
import dev.nanoai.mobile.automation.AutomationRuntimeService
import dev.nanoai.mobile.services.NanoFlutterPanelHost
import dev.nanoai.mobile.services.NanoOverlayHostVisibility
import io.flutter.embedding.engine.FlutterEngine
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel

/**
 * Activity principal de NanoAI Mobile (cliente UI sobre `AudioServiceActivity`).
 *
 * Delega sus responsabilidades concretas en colaboradores especializados:
 * - [MainActivityWindowController]: Edge-to-Edge e inmersión sticky sin fugas de listeners.
 * - [MainActivityNavigationRouter]: rutas iniciales y navegación warm-start por `Intent`.
 * - [MainActivityChannelRegistry]: registro y liberación ordenada de canales Flutter/Android.
 */
class MainActivity : AudioServiceActivity() {

    private val runtimeScope: RuntimeScope
        get() = (application as NanoApplication).runtimeScope

    private val pathPolicy: SecurePathPolicy by lazy { SecurePathPolicy(filesDir) }
    private val downloadService: DownloadService by lazy { DownloadService(pathPolicy) }
    private val deviceMetricsProvider: DeviceMetricsProvider by lazy { DeviceMetricsProvider(this) }
    private val ioScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val mainHandler by lazy { Handler(Looper.getMainLooper()) }

    private val windowController by lazy { MainActivityWindowController(this) }
    private val channelRegistry by lazy {
        MainActivityChannelRegistry(
            activity = this,
            runtimeScope = runtimeScope,
            pathPolicy = pathPolicy,
            downloadService = downloadService,
            deviceMetricsProvider = deviceMetricsProvider,
            ioScope = ioScope,
            mainHandler = mainHandler,
            sinkToken = SINK_UI,
        )
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        AutomationRuntimeService.onUiEngineAttached()
        super.onCreate(savedInstanceState)
        runtimeScope.acquire(RuntimeScope.Holder.UI)
        windowController.configureEdgeToEdge()
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        windowController.applyImmersiveMode()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) windowController.applyImmersiveMode()
    }

    override fun onFlutterUiDisplayed() {
        super.onFlutterUiDisplayed()
        windowController.applyImmersiveMode()
    }

    override fun getInitialRoute(): String? =
        MainActivityNavigationRouter.resolveInitialRoute(this, intent, super.getInitialRoute())

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        MainActivityNavigationRouter.handleNewIntent(this, intent, channelRegistry.navigationChannel)
    }

    override fun onStart() {
        super.onStart()
        channelRegistry.attachUiSink()
    }

    override fun onResume() {
        super.onResume()
        isForeground = true
        NanoOverlayHostVisibility.onHostForeground(true)
        NanoFlutterPanelHost.bindActivity(this)
        channelRegistry.onResume()
        windowController.applyImmersiveMode()
    }

    override fun onStop() {
        if (!isChangingConfigurations) {
            isForeground = false
            NanoOverlayHostVisibility.onHostForeground(false)
        }
        channelRegistry.detachUiSink()
        super.onStop()
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channelRegistry.cleanUpFlutterEngine(flutterEngine)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onDestroy() {
        channelRegistry.disposeAll()
        ioScope.cancel()
        runtimeScope.release(RuntimeScope.Holder.UI)
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        channelRegistry.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun provideFlutterEngine(context: Context): FlutterEngine? {
        val flutterEngine = NanoUiFlutterEngine.obtain(context)
        channelRegistry.registerAutomationStoreChannel(flutterEngine, context)
        return flutterEngine
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        channelRegistry.registerAutomationStoreChannel(flutterEngine, this)
        runtimeScope.acquire(RuntimeScope.Holder.UI)
        AutomationRuntimeService.onUiEngineAttached()
        dev.nanoai.mobile.media.WhatsAppStatusSafReader.attachActivity(this)
        super.configureFlutterEngine(flutterEngine)
        channelRegistry.registerAll(flutterEngine)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (dev.nanoai.mobile.media.WhatsAppStatusSafReader.onActivityResult(this, requestCode, resultCode, data)) return
        dev.nanoai.mobile.channels.PcapdroidChannelHandler.onActivityResult(requestCode, resultCode, data)
        channelRegistry.onActivityResult(requestCode, resultCode, data)
    }

    companion object {
        @Volatile
        var isForeground: Boolean = false

        private val SINK_UI = Any()
    }
}
