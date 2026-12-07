package dev.nanoai.mobile.services

import android.os.Handler
import android.os.Looper
import android.util.Log
import android.webkit.WebView
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import androidx.webkit.WebViewRenderProcess
import androidx.webkit.WebViewRenderProcessClient
import java.util.concurrent.ConcurrentHashMap

/**
 * Supervisa bloqueos y recuperaciones del proceso renderer de Chromium WebView.
 *
 * QUÉ HACE:
 * - Registra un WebViewRenderProcessClient en cada WebView usando AndroidX WebKit.
 * - Detecta cuando el renderer deja de responder (ANR/bucle JS infinito) o vuelve a responder.
 * - Permite terminar explícitamente un renderer colgado cuando el usuario elige reiniciar la pestaña.
 *
 * CÓMO SE CONECTA:
 * - Gestionado por BrowserCompatibilityChannelHandler y reportado a Dart mediante onEvent.
 *
 * POR QUÉ:
 * - Complementa onRenderProcessGone (crashes) con detección temprana de pestañas congeladas.
 */
internal class NanoRendererCrashMonitor(
    private val onEvent: (Map<String, Any>) -> Unit,
) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val trackedProcesses = ConcurrentHashMap<String, WebViewRenderProcess>()
    private val attachedTabs = ConcurrentHashMap<String, String>()

    /** Indica si el dispositivo soporta WebViewRenderProcessClient de AndroidX WebKit. */
    fun isSupported(): Boolean =
        WebViewFeature.isFeatureSupported(WebViewFeature.WEB_VIEW_RENDERER_CLIENT_BASIC_USAGE)

    /** Asocia el monitor al WebView activo de una pestaña concreta. */
    fun attach(webView: WebView, tabId: String, viewId: String): Boolean {
        if (!isSupported()) return false
        return try {
            attachedTabs[tabId] = viewId
            WebViewCompat.setWebViewRenderProcessClient(
                webView,
                object : WebViewRenderProcessClient() {
                    override fun onRenderProcessUnresponsive(
                        view: WebView,
                        renderer: WebViewRenderProcess?,
                    ) {
                        if (renderer != null) {
                            trackedProcesses[tabId] = renderer
                        }
                        val currentUrl = runCatching { view.url.orEmpty() }.getOrDefault("")
                        Log.w(TAG, "Renderer sin respuesta tabId=$tabId url=$currentUrl")
                        dispatch(
                            mapOf(
                                "state" to "unresponsive",
                                "tabId" to tabId,
                                "viewId" to viewId,
                                "url" to currentUrl,
                                "canTerminate" to (renderer != null),
                            ),
                        )
                    }

                    override fun onRenderProcessResponsive(
                        view: WebView,
                        renderer: WebViewRenderProcess?,
                    ) {
                        trackedProcesses.remove(tabId)
                        val currentUrl = runCatching { view.url.orEmpty() }.getOrDefault("")
                        Log.d(TAG, "Renderer recuperado tabId=$tabId")
                        dispatch(
                            mapOf(
                                "state" to "responsive",
                                "tabId" to tabId,
                                "viewId" to viewId,
                                "url" to currentUrl,
                                "canTerminate" to false,
                            ),
                        )
                    }
                },
            )
            true
        } catch (e: Throwable) {
            Log.w(TAG, "No se pudo adjuntar WebViewRenderProcessClient para $tabId: ${e.message}")
            false
        }
    }

    /** Termina un renderer bloqueado si el proceso sigue registrado para esa pestaña. */
    fun terminateRenderer(tabId: String): Boolean {
        val process = trackedProcesses.remove(tabId) ?: return false
        return runCatching {
            val terminated = process.terminate()
            Log.d(TAG, "terminateRenderer($tabId) terminated=$terminated")
            terminated
        }.getOrDefault(false)
    }

    /** Devuelve el viewId actualmente asociado a la pestaña indicada, si existe. */
    fun boundViewId(tabId: String): String? = attachedTabs[tabId]

    /** Libera las referencias de seguimiento y desacopla el cliente nativo al cerrar una pestaña. */
    fun detach(tabId: String, webView: WebView? = null) {
        trackedProcesses.remove(tabId)
        attachedTabs.remove(tabId)
        if (webView != null && isSupported()) {
            runCatching { WebViewCompat.setWebViewRenderProcessClient(webView, null) }
        }
    }

    /** Limpia todo el estado al cerrar el motor Flutter. */
    fun clear() {
        trackedProcesses.clear()
        attachedTabs.clear()
    }

    private fun dispatch(payload: Map<String, Any>) {
        mainHandler.post { onEvent(payload) }
    }

    companion object {
        private const val TAG = "NanoRendererMonitor"
    }
}
