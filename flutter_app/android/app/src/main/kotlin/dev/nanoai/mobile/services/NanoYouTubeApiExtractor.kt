package dev.nanoai.mobile.services

import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

/**
 * Cliente InnerTube de YouTube para extracción nativa directa sin API key ni `yt-dlp`.
 *
 * - QUÉ HACE: Extrae el ID de video de cualquier enlace de YouTube (watch, youtu.be,
 *   Shorts, Live, Music) y consulta `youtubei.googleapis.com/youtubei/v1/player`.
 * - CÓMO FUNCIONA: Obtiene `visitorData` desde `/youtubei/v1/visitor_id` y prueba en orden
 *   los clientes verificados 2026 (`VISIONOS` 1.04 → `VISIONOS` 0.1 → `IOS_PRODUCER` 0.10),
 *   delegando el mapeo de formatos a [NanoYouTubeFormatParser].
 * - POR QUÉ EXISTE: Evita errores 403/SABR de los clientes legacy (`ANDROID_VR`/`IOS`) y
 *   garantiza flujos directos de Música (`M4A`) y Vídeo (`MP4`) en Android (< 160 líneas).
 */
object NanoYouTubeApiExtractor {

    private data class ClientProfile(
        val name: String,
        val version: String,
        val userAgent: String,
        val needsVisitorData: Boolean,
        val extraFields: Map<String, Any>,
    )

    private val CLIENTS = listOf(
        ClientProfile(
            name = "VISIONOS",
            version = "1.04",
            userAgent = "com.google.visionos.youtube/1.04(RealityDevice17,1; U; CPU visionOS 26_6_0 like Mac OS X; US)",
            needsVisitorData = true,
            extraFields = mapOf(
                "clientScreen" to "WATCH",
                "platform" to "MOBILE",
                "deviceMake" to "Apple",
                "deviceModel" to "RealityDevice17,1",
                "osName" to "visionOS",
                "osVersion" to "26.6.0.23O770",
            ),
        ),
        ClientProfile(
            name = "VISIONOS",
            version = "0.1",
            userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_6) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.15",
            needsVisitorData = true,
            extraFields = mapOf(
                "platform" to "MOBILE",
                "deviceMake" to "Apple",
                "deviceModel" to "RealityDevice14,1",
                "osName" to "VISION_OS",
                "osVersion" to "1.3",
            ),
        ),
        ClientProfile(
            name = "IOS_PRODUCER",
            version = "0.10",
            userAgent = "com.google.ios.youtubeproducer/0.10 (iPhone16,2; U; CPU iOS 18_6_2 like Mac OS X;)",
            needsVisitorData = false,
            extraFields = mapOf(
                "deviceMake" to "Apple",
                "deviceModel" to "iPhone16,2",
                "osName" to "iPhone",
                "osVersion" to "18.6.2.22G100",
            ),
        ),
    )

    private val VIDEO_ID_PATTERNS = listOf(
        Regex("""youtu\.be/([a-zA-Z0-9_-]{11})"""),
        Regex("""[?&]v=([a-zA-Z0-9_-]{11})"""),
        Regex("""youtube\.com/(?:shorts|embed|live|v)/([a-zA-Z0-9_-]{11})"""),
    )

    @Volatile private var cachedVisitorData: String? = null
    @Volatile private var cachedVisitorAt: Long = 0L

    fun extractVideoId(url: String): String? =
        VIDEO_ID_PATTERNS.firstNotNullOfOrNull { it.find(url)?.groupValues?.getOrNull(1) }

    fun extract(url: String): List<ResolvedFormatItem> {
        val videoId = extractVideoId(url) ?: return emptyList()
        val visitorData = resolveVisitorData()
        for (client in CLIENTS) {
            val payload = queryPlayer(videoId, client, if (client.needsVisitorData) visitorData else null) ?: continue
            val items = NanoYouTubeFormatParser.parse(videoId, payload)
            if (items.isNotEmpty()) return items
        }
        return emptyList()
    }

    /** Obtiene `visitorData` fresco (caché 15 min) requerido por `VISIONOS` para evitar UNPLAYABLE. */
    private fun resolveVisitorData(): String? {
        val now = System.currentTimeMillis()
        cachedVisitorData?.takeIf { now - cachedVisitorAt < 900_000L }?.let { return it }
        val primary = CLIENTS.first()
        val body = JSONObject().put(
            "context",
            JSONObject().put("client", buildClientJson(primary, null)),
        ).toString()
        val conn = (URL("https://youtubei.googleapis.com/youtubei/v1/visitor_id?prettyPrint=false")
            .openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 5000
            readTimeout = 5000
            doOutput = true
            setRequestProperty("Content-Type", "application/json")
            setRequestProperty("User-Agent", primary.userAgent)
            setRequestProperty("X-Goog-Api-Format-Version", "2")
        }
        return try {
            conn.outputStream.use { it.write(body.toByteArray(Charsets.UTF_8)) }
            if (conn.responseCode !in 200..299) return null
            val json = JSONObject(conn.inputStream.bufferedReader().use { it.readText() })
            val vd = json.optJSONObject("responseContext")?.optString("visitorData", "")?.takeIf { it.isNotEmpty() }
            if (vd != null) {
                cachedVisitorData = vd
                cachedVisitorAt = now
            }
            vd
        } catch (_: Exception) {
            null
        } finally {
            conn.disconnect()
        }
    }

    private fun buildClientJson(client: ClientProfile, visitorData: String?): JSONObject =
        JSONObject().apply {
            put("clientName", client.name)
            put("clientVersion", client.version)
            put("hl", "es")
            put("gl", "US")
            if (!visitorData.isNullOrEmpty()) put("visitorData", visitorData)
            client.extraFields.forEach { (k, v) -> put(k, v) }
        }

    private fun queryPlayer(videoId: String, client: ClientProfile, visitorData: String?): JSONObject? {
        val body = JSONObject().apply {
            put("videoId", videoId)
            put("context", JSONObject().put("client", buildClientJson(client, visitorData)))
            put("contentCheckOk", true)
            put("racyCheckOk", true)
        }.toString()
        val conn = (URL("https://youtubei.googleapis.com/youtubei/v1/player?prettyPrint=false")
            .openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 6000
            readTimeout = 7000
            doOutput = true
            setRequestProperty("Content-Type", "application/json")
            setRequestProperty("User-Agent", client.userAgent)
            setRequestProperty("X-Goog-Api-Format-Version", "2")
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
