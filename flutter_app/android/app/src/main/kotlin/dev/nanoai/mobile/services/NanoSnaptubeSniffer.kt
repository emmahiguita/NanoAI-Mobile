package dev.nanoai.mobile.services

import android.annotation.SuppressLint
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import java.util.Collections
import java.util.concurrent.atomic.AtomicBoolean

/**
 * QUÉ HACE: Ejecuta un `WebView` headless multimodo para detectar flujos descargables
 * de video MP4, audio M4A/MP3 e imágenes HD a partir de una URL web.
 *
 * CÓMO FUNCIONA: Intercepta peticiones de red en `shouldInterceptRequest`, lanza un
 * escaneo DOM en `onPageFinished` delegando el parseo a [NanoSnaptubeDomParser] y
 * garantiza timeout acotado ([TIMEOUT_MS]) más destrucción del `WebView` en [cleanup].
 *
 * POR QUÉ EXISTE: Aísla el ciclo de vida del `WebView` temporal y sus timers para
 * evitar fugas de memoria nativa, manteniéndose por debajo de 200 líneas.
 */
class NanoSnaptubeSniffer(private val context: Context) {

    private val mainHandler = Handler(Looper.getMainLooper())
    private var activeWebView: WebView? = null
    private var activeTimeout: Runnable? = null
    private var activeRetry: Runnable? = null

    /** Resuelve una única URL preferida (audio o video) para descargas rápidas. */
    fun sniff(url: String, audioOnly: Boolean = false, onResult: (String?, String?) -> Unit) {
        sniffFormats(url, "Web", audioOnly) { formats, err ->
            val preferred = if (audioOnly) {
                formats.firstOrNull { it.kind == "audio" } ?: formats.firstOrNull()
            } else {
                formats.firstOrNull { it.kind == "video" } ?: formats.firstOrNull()
            }
            onResult(preferred?.url, if (preferred == null) err else null)
        }
    }

    /** Descubre todos los formatos multimedia disponibles en [url] con timeout acotado. */
    @SuppressLint("SetJavaScriptEnabled")
    fun sniffFormats(
        url: String,
        serviceName: String,
        audioOnly: Boolean = false,
        onResult: (formats: List<ResolvedFormatItem>, error: String?) -> Unit,
    ) {
        mainHandler.post {
            // Destruir síncronamente en el hilo principal evita destruir el WebView recién creado.
            destroyActiveNow()
            val resolved = AtomicBoolean(false)
            val collected = Collections.synchronizedList(mutableListOf<ResolvedFormatItem>())
            val ts = System.currentTimeMillis().toString().takeLast(6)
            val slug = serviceName.lowercase().replace(Regex("[^a-z0-9]"), "").ifEmpty { "web" }

            fun finishIfReady(force: Boolean = false) {
                val snapshot = synchronized(collected) { collected.distinctBy { "${it.kind}:${it.url}" } }
                if (!force && snapshot.isEmpty()) return
                if (resolved.compareAndSet(false, true)) {
                    destroyActiveNow()
                    if (snapshot.isNotEmpty()) onResult(snapshot, null)
                    else onResult(emptyList(), "No se detectó flujo multimedia en $serviceName")
                }
            }

            val timeoutRunnable = Runnable { finishIfReady(force = true) }
            activeTimeout = timeoutRunnable
            mainHandler.postDelayed(timeoutRunnable, TIMEOUT_MS)

            val wv = WebView(context.applicationContext).apply {
                settings.javaScriptEnabled = true
                settings.domStorageEnabled = true
                settings.mediaPlaybackRequiresUserGesture = false
                settings.mixedContentMode = WebSettings.MIXED_CONTENT_COMPATIBILITY_MODE
                settings.userAgentString = MOBILE_UA

                webViewClient = object : WebViewClient() {
                    override fun shouldInterceptRequest(
                        view: WebView?,
                        request: WebResourceRequest?,
                    ): WebResourceResponse? {
                        val reqUrl = request?.url?.toString() ?: return null
                        NanoSnaptubeDomParser.classifyStreamUrl(reqUrl, slug, ts, serviceName)
                            ?.let { collected.add(it) }
                        return super.shouldInterceptRequest(view, request)
                    }

                    override fun onPageFinished(view: WebView?, pageUrl: String?) {
                        super.onPageFinished(view, pageUrl)
                        if (resolved.get() || activeWebView !== view) return
                        runDomScan(view, slug, ts, serviceName, collected) {
                            if (resolved.get() || activeWebView !== view) return@runDomScan
                            val hasAv = synchronized(collected) {
                                collected.any { it.kind == "video" || it.kind == "audio" }
                            }
                            if (hasAv) {
                                finishIfReady(force = true)
                            } else {
                                activeRetry?.let { mainHandler.removeCallbacks(it) }
                                val retry = Runnable {
                                    if (resolved.get() || activeWebView !== view) return@Runnable
                                    runDomScan(view, slug, ts, serviceName, collected) {
                                        val hasAny = synchronized(collected) { collected.isNotEmpty() }
                                        if (hasAny) finishIfReady(force = true)
                                    }
                                }
                                activeRetry = retry
                                mainHandler.postDelayed(retry, 1400L)
                            }
                        }
                    }
                }
            }
            activeWebView = wv
            wv.loadUrl(NanoSnaptubeDomParser.normalizeTargetUrl(url))
        }
    }

    private fun runDomScan(
        view: WebView?,
        slug: String,
        ts: String,
        service: String,
        sink: MutableList<ResolvedFormatItem>,
        afterScan: () -> Unit,
    ) {
        if (view == null || activeWebView !== view) {
            afterScan()
            return
        }
        view.evaluateJavascript(NanoSnaptubeDomParser.DOM_EXTRACTOR_JS) { raw ->
            NanoSnaptubeDomParser.parseDomJson(raw, slug, ts, service, sink)
            afterScan()
        }
    }

    /** Detiene la carga y destruye el `WebView` headless en el hilo principal. */
    fun cleanup() {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            destroyActiveNow()
        } else {
            mainHandler.post { destroyActiveNow() }
        }
    }

    private fun destroyActiveNow() {
        activeTimeout?.let { mainHandler.removeCallbacks(it) }
        activeTimeout = null
        activeRetry?.let { mainHandler.removeCallbacks(it) }
        activeRetry = null
        activeWebView?.apply {
            stopLoading()
            loadUrl("about:blank")
            destroy()
        }
        activeWebView = null
    }

    companion object {
        private const val TIMEOUT_MS = 12_000L
        private const val MOBILE_UA =
            "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36"
    }
}
