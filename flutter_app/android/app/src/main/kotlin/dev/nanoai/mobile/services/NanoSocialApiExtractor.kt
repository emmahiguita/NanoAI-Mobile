package dev.nanoai.mobile.services

import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URI
import java.net.URL
import java.net.URLEncoder

/**
 * Extractor nativo directo sin clave de API para X/Twitter, TikTok, Reddit, Vimeo y Pinterest.
 *
 * QUÉ HACE:
 * Resuelve publicaciones de redes sociales en múltiples variantes (Video HD/SD MP4,
 * Audio MP3/M4A y Galerías de Fotos HD) antes de recurrir al WebView Sniffer.
 * Valida estrictamente el esquema HTTPS y el host real de la URI para evitar SSRF.
 */
object NanoSocialApiExtractor {

    private const val UA =
        "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36"

    private val ALLOWED_FETCH_HOSTS = listOf(
        "api.vxtwitter.com", "tikwm.com", "reddit.com", "redd.it",
        "player.vimeo.com", "pinterest.com", "pin.it",
    )

    private fun isHost(host: String, domain: String): Boolean =
        host == domain || host.endsWith(".$domain")

    private fun isAllowedTarget(uri: URI): Boolean {
        val scheme = uri.scheme?.lowercase() ?: return false
        val host = uri.host?.lowercase() ?: return false
        if (scheme != "https") return false
        return ALLOWED_FETCH_HOSTS.any { isHost(host, it) } || host.startsWith("pinterest.") || host.contains(".pinterest.")
    }

    fun extract(url: String, service: String): List<ResolvedFormatItem> {
        val uri = runCatching { URI(url.trim()) }.getOrNull() ?: return emptyList()
        val scheme = uri.scheme?.lowercase()
        val host = uri.host?.lowercase() ?: return emptyList()
        if (scheme != "https" && scheme != "http") return emptyList()
        return try {
            when {
                isHost(host, "youtube.com") || isHost(host, "youtu.be") -> NanoYouTubeApiExtractor.extract(url)
                isHost(host, "x.com") || isHost(host, "twitter.com") -> extractTwitter(url)
                isHost(host, "tiktok.com") -> extractTikTok(url)
                isHost(host, "reddit.com") || isHost(host, "redd.it") -> extractReddit(url)
                isHost(host, "vimeo.com") -> extractVimeo(url)
                host == "pin.it" || host.startsWith("pinterest.") || host.contains(".pinterest.") -> extractPinterest(url)
                else -> emptyList()
            }
        } catch (_: Exception) {
            emptyList()
        }
    }

    /** Ejecuta GET HTTPS validando cada salto de redirección contra hosts permitidos (anti-SSRF). */
    private fun httpGet(targetUrl: String): String? {
        var current = targetUrl
        for (hop in 0..2) {
            val uri = runCatching { URI(current) }.getOrNull() ?: return null
            if (!isAllowedTarget(uri)) return null
            val conn = (URL(current).openConnection() as HttpURLConnection).apply {
                connectTimeout = 5500
                readTimeout = 5500
                instanceFollowRedirects = false
                setRequestProperty("User-Agent", UA)
                setRequestProperty("Accept", "application/json, text/html, */*")
            }
            try {
                val code = conn.responseCode
                if (code in 300..399) {
                    val loc = conn.getHeaderField("Location")?.trim() ?: return null
                    current = uri.resolve(loc).toString()
                    continue
                }
                return if (code in 200..299) conn.inputStream.bufferedReader().use { it.readText() } else null
            } finally {
                conn.disconnect()
            }
        }
        return null
    }

    private fun extractTwitter(url: String): List<ResolvedFormatItem> {
        val id = Regex("""status/(\d+)""").find(url)?.groupValues?.getOrNull(1) ?: return emptyList()
        val body = httpGet("https://api.vxtwitter.com/Twitter/status/$id") ?: return emptyList()
        val mediaArr = JSONObject(body).optJSONArray("media_extended") ?: return emptyList()
        val ts = id.takeLast(6)
        val items = mutableListOf<ResolvedFormatItem>()
        for (i in 0 until mediaArr.length()) {
            val m = mediaArr.optJSONObject(i) ?: continue
            val type = m.optString("type", "")
            val mediaUrl = m.optString("url", "")
            if (!mediaUrl.startsWith("http")) continue
            if (type == "video" || type == "gif") {
                items.add(ResolvedFormatItem(mediaUrl, "nano_x_video_${i + 1}_$ts.mp4", "video/mp4", "video", "Video HD MP4", null, "X"))
                items.add(ResolvedFormatItem(mediaUrl, "nano_x_audio_${i + 1}_$ts.mp3", "audio/mpeg", "audio", "Audio MP3 (extraído)", null, "X"))
                val thumb = m.optString("thumbnail_url", "")
                if (thumb.startsWith("http")) {
                    items.add(ResolvedFormatItem(thumb, "nano_x_cover_${i + 1}_$ts.jpg", "image/jpeg", "image", "Miniatura HD", null, "X"))
                }
            } else if (type == "image") {
                val orig = if (mediaUrl.contains("pbs.twimg.com/media/") && !mediaUrl.contains("name=")) "$mediaUrl?name=orig" else mediaUrl
                items.add(ResolvedFormatItem(orig, "nano_x_foto_${i + 1}_$ts.jpg", "image/jpeg", "image", "Foto Original HD #${i + 1}", null, "X"))
            }
        }
        return items.distinctBy { "${it.kind}:${it.url}" }
    }

    private fun extractTikTok(url: String): List<ResolvedFormatItem> {
        val enc = URLEncoder.encode(url, "UTF-8")
        val body = httpGet("https://www.tikwm.com/api/?url=$enc&hd=1") ?: return emptyList()
        val data = JSONObject(body).optJSONObject("data") ?: return emptyList()
        val id = data.optString("id", System.currentTimeMillis().toString()).takeLast(6)
        val items = mutableListOf<ResolvedFormatItem>()
        val hd = data.optString("hdplay", "")
        val sd = data.optString("play", "")
        val music = data.optString("music", "")
        val cover = data.optString("origin_cover", data.optString("cover", ""))
        if (hd.startsWith("http")) {
            items.add(ResolvedFormatItem(hd, "nano_tiktok_hd_$id.mp4", "video/mp4", "video", "Video HD (Sin Marca)", data.optLong("hd_size", -1L).takeIf { it > 0 }, "TikTok"))
        }
        if (sd.startsWith("http") && sd != hd) {
            items.add(ResolvedFormatItem(sd, "nano_tiktok_sd_$id.mp4", "video/mp4", "video", "Video Estándar MP4", data.optLong("size", -1L).takeIf { it > 0 }, "TikTok"))
        }
        if (music.startsWith("http")) {
            items.add(ResolvedFormatItem(music, "nano_tiktok_audio_$id.mp3", "audio/mpeg", "audio", "Audio Original MP3", null, "TikTok"))
        }
        val images = data.optJSONArray("images")
        if (images != null) {
            for (i in 0 until images.length()) {
                val img = images.optString(i, "")
                if (img.startsWith("http")) {
                    items.add(ResolvedFormatItem(img, "nano_tiktok_foto_${i + 1}_$id.jpg", "image/jpeg", "image", "Foto Galería #${i + 1}", null, "TikTok"))
                }
            }
        } else if (cover.startsWith("http")) {
            items.add(ResolvedFormatItem(cover, "nano_tiktok_cover_$id.jpg", "image/jpeg", "image", "Portada HD", null, "TikTok"))
        }
        return items
    }

    private fun extractReddit(url: String): List<ResolvedFormatItem> {
        val clean = url.substringBefore("?").removeSuffix("/")
        val body = httpGet("$clean.json?raw_json=1") ?: return emptyList()
        val ts = System.currentTimeMillis().toString().takeLast(6)
        val items = mutableListOf<ResolvedFormatItem>()
        Regex("""https://v\.redd\.it/[a-zA-Z0-9]+/DASH_\d+\.mp4[^"\\\s]*""").findAll(body)
            .map { it.value }.distinct().forEach { vUrl ->
                val res = Regex("""DASH_(\d+)""").find(vUrl)?.groupValues?.getOrNull(1) ?: "HD"
                items.add(ResolvedFormatItem(vUrl, "nano_reddit_${res}p_$ts.mp4", "video/mp4", "video", "Video ${res}p MP4", null, "Reddit"))
                val base = vUrl.substringBefore("/DASH_")
                items.add(ResolvedFormatItem("$base/DASH_AUDIO_128.mp4", "nano_reddit_audio_$ts.m4a", "audio/mp4", "audio", "Audio Reddit M4A", null, "Reddit"))
            }
        Regex("""https://i\.redd\.it/[a-zA-Z0-9]+\.(jpg|png|gif|webp)""").findAll(body)
            .map { it.value }.distinct().forEachIndexed { idx, img ->
                items.add(ResolvedFormatItem(img, "nano_reddit_img_${idx + 1}_$ts.jpg", "image/jpeg", "image", "Foto HD #${idx + 1}", null, "Reddit"))
            }
        return items.distinctBy { it.url }
    }

    private fun extractVimeo(url: String): List<ResolvedFormatItem> {
        val id = Regex("""vimeo\.com/(?:video/)?(\d+)""").find(url)?.groupValues?.getOrNull(1) ?: return emptyList()
        val body = httpGet("https://player.vimeo.com/video/$id/config") ?: return emptyList()
        val prog = JSONObject(body).optJSONObject("request")?.optJSONObject("files")?.optJSONArray("progressive") ?: return emptyList()
        val items = mutableListOf<ResolvedFormatItem>()
        for (i in 0 until prog.length()) {
            val p = prog.optJSONObject(i) ?: continue
            val vUrl = p.optString("url", "")
            val q = p.optString("quality", "HD")
            if (vUrl.startsWith("http")) items.add(ResolvedFormatItem(vUrl, "nano_vimeo_${q}_$id.mp4", "video/mp4", "video", "Video $q MP4", null, "Vimeo"))
        }
        return items
    }

    private fun extractPinterest(url: String): List<ResolvedFormatItem> {
        val html = httpGet(url) ?: return emptyList()
        val ts = System.currentTimeMillis().toString().takeLast(6)
        val items = mutableListOf<ResolvedFormatItem>()
        Regex("""https://v\d*\.pinimg\.com/videos/[^"'\s\\]+\.mp4""").findAll(html).map { it.value }.distinct().forEachIndexed { i, v ->
            items.add(ResolvedFormatItem(v, "nano_pinterest_vid_${i + 1}_$ts.mp4", "video/mp4", "video", "Video Pinterest MP4", null, "Pinterest"))
        }
        Regex("""https://i\.pinimg\.com/(?:originals|736x)/[^"'\s\\]+\.(?:jpg|png|webp)""").findAll(html).map { it.value }.distinct().take(6).forEachIndexed { i, img ->
            items.add(ResolvedFormatItem(img, "nano_pinterest_foto_${i + 1}_$ts.jpg", "image/jpeg", "image", "Foto Pinterest HD #${i + 1}", null, "Pinterest"))
        }
        return items
    }
}
