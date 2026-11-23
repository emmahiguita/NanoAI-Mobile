package dev.nanoai.mobile.services

import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

/**
 * Cliente InnerTube de YouTube para extracción nativa directa sin API key ni `yt-dlp`.
 *
 * - QUÉ HACE: Extrae el ID de video de cualquier enlace de YouTube (watch, youtu.be,
 *   Shorts, Live, Music) y consulta `youtubei/v1/player` con perfiles móviles.
 * - CÓMO FUNCIONA: Intenta `ANDROID_VR` y, como respaldo, `IOS`; delega el mapeo de
 *   formatos MP4/M4A/Portada a [NanoYouTubeFormatParser].
 * - POR QUÉ EXISTE: Garantiza descargas instantáneas de YouTube en cualquier Android
 *   sin depender de binarios Linux externos ni APIs de pago.
 */
object NanoYouTubeApiExtractor {

    private data class ClientProfile(
        val name: String,
        val version: String,
        val userAgent: String,
        val extraFields: Map<String, Any>,
    )

    private val CLIENTS = listOf(
        ClientProfile(
            name = "ANDROID_VR",
            version = "1.60.19",
            userAgent = "com.google.android.apps.youtube.vr.oculus/1.60.19 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip",
            extraFields = mapOf("androidSdkVersion" to 32),
        ),
        ClientProfile(
            name = "IOS",
            version = "19.45.4",
            userAgent = "com.google.ios.youtube/19.45.4 (iPhone16,2; U; CPU iOS 18_1_0 like Mac OS X;)",
            extraFields = mapOf("deviceMake" to "Apple", "deviceModel" to "iPhone16,2"),
        ),
    )

    private val VIDEO_ID_PATTERNS = listOf(
        Regex("""youtu\.be/([a-zA-Z0-9_-]{11})"""),
        Regex("""[?&]v=([a-zA-Z0-9_-]{11})"""),
        Regex("""youtube\.com/(?:shorts|embed|live|v)/([a-zA-Z0-9_-]{11})"""),
    )

    fun extractVideoId(url: String): String? =
        VIDEO_ID_PATTERNS.firstNotNullOfOrNull { it.find(url)?.groupValues?.getOrNull(1) }

    fun extract(url: String): List<ResolvedFormatItem> {
        val videoId = extractVideoId(url) ?: return emptyList()
        for (client in CLIENTS) {
            val payload = queryPlayer(videoId, client) ?: continue
            val items = NanoYouTubeFormatParser.parse(videoId, payload)
            if (items.isNotEmpty()) return items
        }
        return emptyList()
    }

    private fun queryPlayer(videoId: String, client: ClientProfile): JSONObject? {
        val clientJson = JSONObject().apply {
            put("clientName", client.name)
            put("clientVersion", client.version)
            put("hl", "es")
            put("gl", "US")
            client.extraFields.forEach { (k, v) -> put(k, v) }
        }
        val body = JSONObject().apply {
            put("videoId", videoId)
            put("context", JSONObject().put("client", clientJson))
            put("contentCheckOk", true)
            put("racyCheckOk", true)
        }.toString()

        val conn = (URL("https://www.youtube.com/youtubei/v1/player?prettyPrint=false")
            .openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 6000
            readTimeout = 7000
            doOutput = true
            setRequestProperty("Content-Type", "application/json")
            setRequestProperty("User-Agent", client.userAgent)
            setRequestProperty("Origin", "https://www.youtube.com")
        }
        return try {
            conn.outputStream.use { it.write(body.toByteArray(Charsets.UTF_8)) }
            if (conn.responseCode !in 200..299) return null
            val json = JSONObject(conn.inputStream.bufferedReader().use { it.readText() })
            if (json.optJSONObject("playabilityStatus")?.optString("status") == "OK") json else null
        } catch (_: Exception) {
            null
        } finally {
            conn.disconnect()
        }
    }
}
