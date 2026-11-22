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
import org.json.JSONArray
import java.util.Collections
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Sniffer WebView headless multimodo (Video MP4, Audio M4A/MP3 y Galería de Fotos).
 *
 * QUÉ HACE:
 * Carga la URL objetivo en un WebView oculto con User-Agent móvil, intercepta
 * flujos CDN reales en `shouldInterceptRequest` y ejecuta un extractor JS sobre
 * `ytInitialPlayerResponse`, `hd_src`/`sd_src`, `<video>`, `<audio>` e imágenes HD.
 */
class NanoSnaptubeSniffer(private val context: Context) {

    private val mainHandler = Handler(Looper.getMainLooper())
    private var activeWebView: WebView? = null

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

    @SuppressLint("SetJavaScriptEnabled")
    fun sniffFormats(
        url: String,
        serviceName: String,
        audioOnly: Boolean = false,
        onResult: (formats: List<ResolvedFormatItem>, error: String?) -> Unit,
    ) {
        mainHandler.post {
            cleanup()
            val resolved = AtomicBoolean(false)
            val collected = Collections.synchronizedList(mutableListOf<ResolvedFormatItem>())
            val ts = System.currentTimeMillis().toString().takeLast(6)
            val slug = serviceName.lowercase().replace(Regex("[^a-z0-9]"), "").ifEmpty { "web" }

            fun finishIfReady(force: Boolean = false) {
                val snapshot = synchronized(collected) { collected.distinctBy { "${it.kind}:${it.url}" } }
                if (!force && snapshot.isEmpty()) return
                if (resolved.compareAndSet(false, true)) {
                    cleanup()
                    if (snapshot.isNotEmpty()) onResult(snapshot, null)
                    else onResult(emptyList(), "No se detectó flujo multimedia en $serviceName")
                }
            }

            val timeoutRunnable = Runnable { finishIfReady(force = true) }
            mainHandler.postDelayed(timeoutRunnable, TIMEOUT_MS)

            val wv = WebView(context.applicationContext).apply {
                settings.javaScriptEnabled = true
                settings.domStorageEnabled = true
                settings.mediaPlaybackRequiresUserGesture = false
                settings.mixedContentMode = WebSettings.MIXED_CONTENT_COMPATIBILITY_MODE
                settings.userAgentString = MOBILE_UA

                webViewClient = object : WebViewClient() {
                    override fun shouldInterceptRequest(view: WebView?, request: WebResourceRequest?): WebResourceResponse? {
                        val reqUrl = request?.url?.toString() ?: return null
                        classifyStreamUrl(reqUrl, slug, ts, serviceName)?.let { item ->
                            collected.add(item)
                        }
                        return super.shouldInterceptRequest(view, request)
                    }

                    override fun onPageFinished(view: WebView?, pageUrl: String?) {
                        super.onPageFinished(view, pageUrl)
                        runDomScan(view, slug, ts, serviceName, collected) {
                            if (collected.any { it.kind == "video" || it.kind == "audio" }) {
                                mainHandler.removeCallbacks(timeoutRunnable)
                                finishIfReady(force = true)
                            } else {
                                mainHandler.postDelayed({
                                    runDomScan(view, slug, ts, serviceName, collected) {
                                        if (collected.isNotEmpty()) {
                                            mainHandler.removeCallbacks(timeoutRunnable)
                                            finishIfReady(force = true)
                                        }
                                    }
                                }, 1400L)
                            }
                        }
                    }
                }
            }
            activeWebView = wv
            wv.loadUrl(normalizeTargetUrl(url))
        }
    }

    private fun runDomScan(
        view: WebView?, slug: String, ts: String, service: String,
        sink: MutableList<ResolvedFormatItem>, afterScan: () -> Unit,
    ) {
        if (view == null) { afterScan(); return }
        view.evaluateJavascript(DOM_EXTRACTOR_JS) { raw ->
            parseDomJson(raw, slug, ts, service, sink)
            afterScan()
        }
    }

    private fun parseDomJson(raw: String?, slug: String, ts: String, service: String, sink: MutableList<ResolvedFormatItem>) {
        val cleaned = raw?.trim()?.removeSurrounding("\"")?.replace("\\\"", "\"")?.replace("\\\\", "\\") ?: return
        if (!cleaned.startsWith("[")) return
        try {
            val arr = JSONArray(cleaned)
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                val u = obj.optString("url", "")
                if (!u.startsWith("http") || u.startsWith("blob:")) continue
                val kind = obj.optString("kind", "video")
                val q = obj.optString("quality", if (kind == "audio") "Audio M4A/MP3" else "Video MP4")
                val thumb = obj.optString("thumbnail", "").trim().takeIf { it.startsWith("http") }
                val title = obj.optString("title", "").trim().takeIf { it.isNotEmpty() }
                val ext = when (kind) { "audio" -> "m4a"; "image" -> "jpg"; else -> "mp4" }
                val mime = when (kind) { "audio" -> "audio/mp4"; "image" -> "image/jpeg"; else -> "video/mp4" }
                sink.add(ResolvedFormatItem(u, "nano_${slug}_${i + 1}_$ts.$ext", mime, kind, q, null, service, thumb, title))
            }
        } catch (_: Exception) {}
    }

    fun cleanup() {
        mainHandler.post {
            activeWebView?.apply { stopLoading(); loadUrl("about:blank"); destroy() }
            activeWebView = null
        }
    }

    companion object {
        private const val TIMEOUT_MS = 12_000L
        private const val MOBILE_UA =
            "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36"

        private fun normalizeTargetUrl(url: String): String =
            url.replace("://www.youtube.com/", "://m.youtube.com/").replace("://youtube.com/", "://m.youtube.com/")

        private fun classifyStreamUrl(url: String, slug: String, ts: String, service: String): ResolvedFormatItem? {
            val l = url.lowercase()
            if (l.startsWith("blob:") || l.startsWith("data:") || l.contains(".m3u8") || l.contains(".mpd")) return null
            val isAudio = l.contains("mime=audio") || l.contains(".m4a") || l.contains(".mp3")
            val isVideo = l.contains("googlevideo.com/videoplayback") || l.contains(".mp4?") ||
                l.endsWith(".mp4") || l.contains("video.twimg.com") || l.contains("v.redd.it") ||
                (l.contains("fbcdn.net") && l.contains(".mp4")) || (l.contains("cdninstagram.com") && l.contains(".mp4")) ||
                l.contains("tiktokcdn.com") || l.contains("tiktokv.com")
            if (!isAudio && !isVideo) return null
            return ResolvedFormatItem(
                url, "nano_${slug}_$ts.${if (isAudio) "m4a" else "mp4"}",
                if (isAudio) "audio/mp4" else "video/mp4", if (isAudio) "audio" else "video",
                if (isAudio) "Audio Original M4A" else "Video Directo MP4", null, service,
            )
        }

        private const val DOM_EXTRACTOR_JS = """
            (function() {
                var out = [];
                try {
                    var ogI = document.querySelector('meta[property="og:image"], meta[name="twitter:image"]');
                    var thumb = (ogI && ogI.content) ? ogI.content : '';
                    var ogT = document.querySelector('meta[property="og:title"]');
                    var title = (ogT && ogT.content) ? ogT.content : (document.title || '');
                    function add(url, kind, quality) {
                        if (url && url.indexOf('http') === 0) out.push({url: url, kind: kind, quality: quality, thumbnail: thumb, title: title});
                    }
                    if (window.ytInitialPlayerResponse && window.ytInitialPlayerResponse.streamingData) {
                        var vd = window.ytInitialPlayerResponse.videoDetails || {};
                        if (vd.title) title = vd.title;
                        var sd = window.ytInitialPlayerResponse.streamingData;
                        (sd.formats || []).forEach(function(f) { if (f.url) add(f.url, 'video', (f.qualityLabel || 'HD') + ' MP4'); });
                        (sd.adaptiveFormats || []).forEach(function(f) {
                            if (f.url && f.mimeType && f.mimeType.indexOf('audio/') === 0) add(f.url, 'audio', 'Audio YouTube M4A');
                        });
                    }
                    document.querySelectorAll('video, video source').forEach(function(v) { add(v.currentSrc || v.src, 'video', 'Video MP4'); });
                    document.querySelectorAll('audio, audio source').forEach(function(a) { add(a.currentSrc || a.src, 'audio', 'Audio MP3/M4A'); });
                    var ogV = document.querySelector('meta[property="og:video:secure_url"], meta[property="og:video"]');
                    if (ogV && ogV.content) add(ogV.content, 'video', 'Video Principal MP4');
                    if (thumb) add(thumb, 'image', 'Foto / Portada HD');
                } catch(e) {}
                return JSON.stringify(out.slice(0, 10));
            })();
        """
    }
}
