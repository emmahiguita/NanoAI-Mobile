package dev.nanoai.mobile.channels

import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.WindowInsets
import android.view.inputmethod.InputMethodManager
import android.webkit.WebView
import com.pichillilorenzo.flutter_inappwebview_android.InAppWebViewFlutterPlugin
import dev.nanoai.mobile.services.NanoApkInspector
import dev.nanoai.mobile.services.NanoBrowserProfileManager
import dev.nanoai.mobile.services.NanoRendererCrashMonitor
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Completa capacidades Android que flutter_inappwebview no publica en Dart.
 *
 * QUÉ HACE:
 * - Sincroniza User-Agent y Client Hints nativos mediante [BrowserIdentityHelper].
 * - Gestiona perfiles aislados MULTI_PROFILE y cookies de terceros mediante [NanoBrowserProfileManager].
 * - Supervisa bloqueos y recuperación del proceso renderer mediante [NanoRendererCrashMonitor].
 * - Inspecciona descargas y APKs (SHA-256, MIME real, permisos y firma) vía [NanoApkInspector].
 * - Delega permisos WebRTC al coordinador runtime existente.
 *
 * CÓMO SE CONECTA:
 * - Registrado en [dev.nanoai.mobile.MainActivityChannelRegistry] bajo [CHANNEL_NAME].
 */
internal class BrowserCompatibilityChannelHandler(
    flutterEngine: FlutterEngine,
    appContext: Context,
    private val requestWebMedia: (Boolean, Boolean, MethodChannel.Result) -> Unit,
) : MethodChannel.MethodCallHandler {

    private val appCtx = appContext.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
    private val webViewPlugin = flutterEngine.plugins
        .get(InAppWebViewFlutterPlugin::class.java) as? InAppWebViewFlutterPlugin
    private val identityHelper = BrowserIdentityHelper()
    private val profileManager = NanoBrowserProfileManager()
    private val apkInspector = NanoApkInspector(appContext.applicationContext)
    private val rendererMonitor = NanoRendererCrashMonitor { event ->
        runCatching { channel.invokeMethod("onRendererEvent", event) }
    }

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "setDesktopIdentity" -> {
                val viewId = call.argument<String>("viewId").orEmpty()
                result.success(
                    identityHelper.applyIdentity(
                        targets = resolveWebViews(viewId),
                        viewId = viewId,
                        enabled = call.argument<Boolean>("enabled") == true,
                        forceMobileLayout = call.argument<Boolean>("forceMobileLayout") == true,
                    ),
                )
            }
            "requestMediaPermissions" -> requestWebMedia(
                call.argument<Boolean>("camera") == true,
                call.argument<Boolean>("microphone") == true,
                result,
            )
            "isMultiProfileSupported" -> result.success(profileManager.isMultiProfileSupported())
            "createProfile" -> result.success(
                profileManager.createProfile(call.argument<String>("profileName").orEmpty()),
            )
            "destroyProfile" -> result.success(
                profileManager.destroyProfile(call.argument<String>("profileName").orEmpty()),
            )
            "listProfiles" -> result.success(profileManager.listProfiles())
            "setActiveProfile" -> {
                val viewId = call.argument<String>("viewId").orEmpty()
                val profileName = call.argument<String>("profileName").orEmpty()
                val webView = resolveWebViews(viewId).firstOrNull()?.second
                if (webView == null) {
                    result.success(
                        mapOf(
                            "supported" to profileManager.isMultiProfileSupported(),
                            "applied" to false,
                            "profile" to profileName,
                            "reason" to "WebView no encontrada para viewId=$viewId",
                        ),
                    )
                } else {
                    result.success(profileManager.setActiveProfile(webView, profileName))
                }
            }
            "setThirdPartyCookies" -> {
                val viewId = call.argument<String>("viewId").orEmpty()
                val allow = call.argument<Boolean>("allow") == true
                val targets = resolveWebViews(viewId)
                val applied = targets.isNotEmpty() && targets.all { (_, view) ->
                    profileManager.setThirdPartyCookies(view, allow)
                }
                result.success(applied)
            }
            "clearProfileCookies" -> result.success(
                profileManager.clearProfileCookies(call.argument<String>("profileName").orEmpty()),
            )
            "attachRendererMonitor" -> {
                val viewId = call.argument<String>("viewId").orEmpty()
                val tabId = call.argument<String>("tabId").orEmpty()
                val webView = resolveWebViews(viewId).firstOrNull()?.second
                result.success(
                    webView != null && tabId.isNotEmpty() &&
                        rendererMonitor.attach(webView, tabId, viewId),
                )
            }
            "terminateRenderer" -> result.success(
                rendererMonitor.terminateRenderer(call.argument<String>("tabId").orEmpty()),
            )
            "detachRendererMonitor" -> {
                rendererMonitor.detach(call.argument<String>("tabId").orEmpty())
                result.success(true)
            }
            "inspectDownloadedFile" -> {
                val path = call.argument<String>("path").orEmpty()
                val declaredMime = call.argument<String>("declaredMime").orEmpty()
                val sourceUrl = call.argument<String>("sourceUrl").orEmpty()
                Thread {
                    val report = apkInspector.inspectFile(path, declaredMime, sourceUrl)
                    mainHandler.post { result.success(report) }
                }.start()
            }
            "hideSoftKeyboard" -> {
                mainHandler.post {
                    val act = webViewPlugin?.activity
                    val decor = act?.window?.decorView
                    decor?.clearFocus()
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        decor?.windowInsetsController?.hide(WindowInsets.Type.ime())
                    }
                    val imm = (act ?: appCtx).getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
                    decor?.windowToken?.let { imm?.hideSoftInputFromWindow(it, 0) }
                    result.success(true)
                }
            }
            else -> result.notImplemented()
        }
    }

    /** Localiza el WebView nativo por viewId o devuelve todas las vistas keepAlive activas. */
    private fun resolveWebViews(viewId: String): List<Pair<String, WebView>> {
        val manager = webViewPlugin?.inAppWebViewManager ?: return emptyList()
        return if (viewId.isNotEmpty()) {
            val target = manager.keepAliveWebViews[viewId]?.webView ?: return emptyList()
            listOf(viewId to target)
        } else {
            manager.keepAliveWebViews.mapNotNull { (k, v) -> v?.webView?.let { k to it } }
        }
    }

    /** Desconecta el canal y libera referencias a WebViews y monitores activos. */
    fun close() {
        channel.setMethodCallHandler(null)
        identityHelper.clear()
        rendererMonitor.clear()
    }

    companion object {
        const val CHANNEL_NAME = "com.nanoai/browser_compatibility"
    }
}
