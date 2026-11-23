package dev.nanoai.mobile.services

import org.json.JSONArray
import org.json.JSONObject

/**
 * Parser de respuestas InnerTube de YouTube hacia variantes [ResolvedFormatItem].
 *
 * - QUÉ HACE: Convierte `videoDetails` y `streamingData` en opciones listas para la hoja
 *   de descargas de Búho AI (Video MP4 con audio, Audio M4A, Video HD y Miniatura HD).
 * - CÓMO FUNCIONA: Selecciona los mejores flujos con URL directa sin cifrado, calcula
 *   duración legible y sanitiza el nombre de archivo para Android DownloadManager.
 * - POR QUÉ EXISTE: Separa el mapeo de formatos del transporte HTTP (SRP, < 200 líneas).
 */
internal object NanoYouTubeFormatParser {

    fun parse(videoId: String, json: JSONObject): List<ResolvedFormatItem> {
        val details = json.optJSONObject("videoDetails")
        val title = details?.optString("title", "")?.trim().orEmpty()
        val duration = formatDuration(details?.optString("lengthSeconds", "")?.toLongOrNull())
        val thumb = pickThumbnail(details, videoId)
        val safeName = sanitizeFilename(title.ifEmpty { "youtube_$videoId" })
        val streaming = json.optJSONObject("streamingData") ?: return emptyList()

        val items = mutableListOf<ResolvedFormatItem>()
        collectMuxed(streaming.optJSONArray("formats"), safeName, title, duration, thumb, items)
        collectAdaptive(streaming.optJSONArray("adaptiveFormats"), safeName, title, duration, thumb, items)
        if (thumb.startsWith("http")) {
            items.add(
                item(thumb, "${safeName}_portada.jpg", "image/jpeg", "image", "Miniatura HD", null, thumb, title, duration),
            )
        }
        return items.distinctBy { "${it.kind}:${it.quality}" }
    }

    private fun collectMuxed(
        arr: JSONArray?,
        safeName: String,
        title: String,
        duration: String?,
        thumb: String,
        out: MutableList<ResolvedFormatItem>,
    ) {
        if (arr == null) return
        for (i in 0 until arr.length()) {
            val f = arr.optJSONObject(i) ?: continue
            val directUrl = f.optString("url", "")
            if (!directUrl.startsWith("http")) continue
            val mime = f.optString("mimeType", "video/mp4").substringBefore(";").trim()
            val label = f.optString("qualityLabel", "MP4")
            val size = f.optString("contentLength", "").toLongOrNull()?.takeIf { it > 0 }
            out.add(item(directUrl, "${safeName}_$label.mp4", mime, "video", "Video $label (MP4 + Audio)", size, thumb, title, duration))
        }
    }

    private fun collectAdaptive(
        arr: JSONArray?,
        safeName: String,
        title: String,
        duration: String?,
        thumb: String,
        out: MutableList<ResolvedFormatItem>,
    ) {
        if (arr == null) return
        val audio = mutableListOf<JSONObject>()
        val video = mutableListOf<JSONObject>()
        for (i in 0 until arr.length()) {
            val f = arr.optJSONObject(i) ?: continue
            if (!f.optString("url", "").startsWith("http")) continue
            val mime = f.optString("mimeType", "").lowercase()
            when {
                mime.startsWith("audio/mp4") -> audio.add(f)
                mime.startsWith("video/mp4") && f.optInt("height", 0) in 720..1080 -> video.add(f)
            }
        }
        audio.sortedByDescending { it.optInt("bitrate", 0) }.take(2).forEach { f ->
            val kbps = (f.optInt("bitrate", 128000) / 1000).coerceAtLeast(64)
            val size = f.optString("contentLength", "").toLongOrNull()?.takeIf { it > 0 }
            out.add(item(f.optString("url"), "${safeName}_${kbps}k.m4a", "audio/mp4", "audio", "Audio M4A (${kbps} kbps)", size, thumb, title, duration))
        }
        video.sortedByDescending { it.optInt("height", 0) }
            .distinctBy { it.optInt("height", 0) }.take(2).forEach { f ->
                val label = f.optString("qualityLabel", "${f.optInt("height")}p")
                val size = f.optString("contentLength", "").toLongOrNull()?.takeIf { it > 0 }
                out.add(item(f.optString("url"), "${safeName}_${label}_hd.mp4", "video/mp4", "video", "Video HD $label (solo video)", size, thumb, title, duration))
            }
    }

    private fun item(
        url: String,
        filename: String,
        mime: String,
        kind: String,
        quality: String,
        size: Long?,
        thumb: String,
        title: String,
        duration: String?,
    ) = ResolvedFormatItem(
        url = url,
        filename = filename,
        mimeType = mime,
        kind = kind,
        quality = quality,
        sizeBytes = size,
        sourceService = "YouTube",
        thumbnail = thumb,
        title = title.ifEmpty { null },
        duration = duration,
    )

    private fun pickThumbnail(details: JSONObject?, videoId: String): String {
        val thumbs = details?.optJSONObject("thumbnail")?.optJSONArray("thumbnails")
        var best = "https://i.ytimg.com/vi/$videoId/hqdefault.jpg"
        var maxW = 0
        if (thumbs != null) {
            for (i in 0 until thumbs.length()) {
                val t = thumbs.optJSONObject(i) ?: continue
                val w = t.optInt("width", 0)
                val u = t.optString("url", "")
                if (w >= maxW && u.startsWith("http")) {
                    maxW = w
                    best = u
                }
            }
        }
        return best
    }

    private fun formatDuration(seconds: Long?): String? {
        if (seconds == null || seconds <= 0) return null
        val h = seconds / 3600
        val m = (seconds % 3600) / 60
        val s = seconds % 60
        return if (h > 0) "%d:%02d:%02d".format(h, m, s) else "%d:%02d".format(m, s)
    }

    private fun sanitizeFilename(raw: String): String =
        raw.replace(Regex("""[^\p{L}\p{N}_\- ]+"""), "")
            .trim()
            .replace(Regex("""\s+"""), "_")
            .take(48)
            .ifEmpty { "youtube_media" }
}
