package dev.nanoai.mobile.services

import org.json.JSONArray

/**
 * QUÉ HACE: Clasifica URLs CDN interceptadas, normaliza destinos móviles y decodifica
 * los resultados JSON del script DOM de [NanoSnaptubeSniffer].
 *
 * CÓMO FUNCIONA: Filtra esquemas no descargables (`blob:`, `data:`, HLS/DASH), mapea
 * patrones conocidos de video/audio a [ResolvedFormatItem] y provee [DOM_EXTRACTOR_JS].
 *
 * POR QUÉ EXISTE: Separa el parseo y las reglas de clasificación multimedia del ciclo
 * de vida del `WebView` headless en [NanoSnaptubeSniffer] (`< 200` líneas).
 */
internal object NanoSnaptubeDomParser {

    /** Normaliza URLs de escritorio de YouTube a su variante móvil. */
    fun normalizeTargetUrl(url: String): String =
        url.replace("://www.youtube.com/", "://m.youtube.com/")
            .replace("://youtube.com/", "://m.youtube.com/")

    /** Clasifica una petición de red interceptada en un formato multimedia descargable. */
    fun classifyStreamUrl(
        url: String,
        slug: String,
        ts: String,
        service: String,
    ): ResolvedFormatItem? {
        val l = url.lowercase()
        if (l.startsWith("blob:") || l.startsWith("data:") || l.contains(".m3u8") || l.contains(".mpd")) {
            return null
        }
        val isAudio = l.contains("mime=audio") || l.contains(".m4a") || l.contains(".mp3")
        val isVideo = l.contains("googlevideo.com/videoplayback") || l.contains(".mp4?") ||
            l.endsWith(".mp4") || l.contains("video.twimg.com") || l.contains("v.redd.it") ||
            (l.contains("fbcdn.net") && l.contains(".mp4")) ||
            (l.contains("cdninstagram.com") && l.contains(".mp4")) ||
            l.contains("tiktokcdn.com") || l.contains("tiktokv.com")
        if (!isAudio && !isVideo) return null
        return ResolvedFormatItem(
            url,
            "nano_${slug}_$ts.${if (isAudio) "m4a" else "mp4"}",
            if (isAudio) "audio/mp4" else "video/mp4",
            if (isAudio) "audio" else "video",
            if (isAudio) "Audio Original M4A" else "Video Directo MP4",
            null,
            service,
        )
    }

    /** Decodifica la respuesta JSON del script DOM y agrega formatos válidos a [sink]. */
    fun parseDomJson(
        raw: String?,
        slug: String,
        ts: String,
        service: String,
        sink: MutableList<ResolvedFormatItem>,
    ) {
        val cleaned = raw?.trim()?.removeSurrounding("\"")
            ?.replace("\\\"", "\"")
            ?.replace("\\\\", "\\") ?: return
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
                sink.add(
                    ResolvedFormatItem(
                        u, "nano_${slug}_${i + 1}_$ts.$ext", mime, kind, q, null, service, thumb, title,
                    ),
                )
            }
        } catch (_: Exception) {
            // Respuesta JS no estructurada: se descarta sin romper la sesión del sniffer.
        }
    }

    const val DOM_EXTRACTOR_JS = """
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
