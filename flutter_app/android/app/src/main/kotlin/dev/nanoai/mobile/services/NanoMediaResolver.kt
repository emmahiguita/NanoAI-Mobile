package dev.nanoai.mobile.services

import android.content.Context
import android.os.Handler
import android.os.Looper
import java.util.concurrent.Executors

/**
 * Resultado consolidado de resolución multimedia con soporte multiformato.
 *
 * QUÉ HACE:
 * Mantiene compatibilidad total hacia atrás (`downloadUrl`, `filename`, `isAudioOnly`,
 * `sourceService`) mientras expone `formats` con todas las variantes encontradas
 * (Video HD/SD MP4, Audio MP3/M4A y Galerías de Fotos HD).
 */
data class ResolvedMedia(
    val downloadUrl: String,
    val filename: String,
    val isAudioOnly: Boolean,
    val sourceService: String,
    val formats: List<ResolvedFormatItem> = emptyList(),
)

/**
 * Orquestador de resolución multimedia de 3 niveles para Búho AI:
 * 1. `NanoCliMediaExtractor` (`yt-dlp` / `gallery-dl` en el rootfs Linux de Nano).
 * 2. `NanoSocialApiExtractor` (extractores nativos directos para X, TikTok, Reddit, Vimeo, Pinterest).
 * 3. `NanoSnaptubeSniffer` (WebView headless con extracción DOM y red para YouTube, Instagram, Facebook).
 */
class NanoMediaResolver(private val context: Context) {

    private val sniffer = NanoSnaptubeSniffer(context)
    // Pool acotado de 2 hilos daemon para evitar proliferación sin límite de hilos nativos.
    private val worker = Executors.newFixedThreadPool(2) { r ->
        Thread(r, "nano-media-resolver").apply { isDaemon = true }
    }
    private val mainHandler = Handler(Looper.getMainLooper())

    fun resolveMedia(
        url: String,
        isAudioOnly: Boolean = false,
        onResult: (media: ResolvedMedia?, error: String?) -> Unit,
    ) {
        val service = detectService(url)
        try {
            worker.execute {
                try {
                    val cliFormats = NanoCliMediaExtractor.extractFormats(context, url, service)
                    if (cliFormats.isNotEmpty()) {
                        val media = buildResolvedMedia(cliFormats, isAudioOnly, service)
                        mainHandler.post { onResult(media, null) }
                        return@execute
                    }

                    val apiFormats = NanoSocialApiExtractor.extract(url, service)
                    if (apiFormats.isNotEmpty()) {
                        val media = buildResolvedMedia(apiFormats, isAudioOnly, service)
                        mainHandler.post { onResult(media, null) }
                        return@execute
                    }

                    mainHandler.post {
                        sniffer.sniffFormats(url, service, isAudioOnly) { sniffed, error ->
                            if (sniffed.isNotEmpty()) {
                                onResult(buildResolvedMedia(sniffed, isAudioOnly, service), null)
                            } else {
                                onResult(null, error ?: "No se encontró flujo descargable en $service")
                            }
                        }
                    }
                } catch (t: Throwable) {
                    mainHandler.post {
                        onResult(null, t.message ?: "Error interno resolviendo $service")
                    }
                }
            }
        } catch (t: Throwable) {
            mainHandler.post { onResult(null, t.message ?: "Resolver no disponible") }
        }
    }

    private fun buildResolvedMedia(
        formats: List<ResolvedFormatItem>,
        isAudioOnly: Boolean,
        service: String,
    ): ResolvedMedia {
        val primary = if (isAudioOnly) {
            formats.firstOrNull { it.kind == "audio" } ?: formats.first()
        } else {
            formats.firstOrNull { it.kind == "video" } ?: formats.first()
        }
        return ResolvedMedia(
            downloadUrl = primary.url,
            filename = primary.filename,
            isAudioOnly = isAudioOnly || primary.kind == "audio",
            sourceService = service,
            formats = formats,
        )
    }

    fun destroy() {
        worker.shutdownNow()
        sniffer.cleanup()
    }

    companion object {
        private val SOCIAL_HOSTS = listOf(
            "youtube.com/", "youtu.be/",
            "facebook.com/", "fb.watch/", "fb.com/",
            "instagram.com/", "instagr.am/",
            "tiktok.com/", "vm.tiktok.com/",
            "twitter.com/", "x.com/", "t.co/",
            "reddit.com/", "redd.it/", "v.redd.it/",
            "pinterest.com/", "pin.it/",
            "vimeo.com/", "dailymotion.com/",
            "threads.net/", "bsky.app/", "soundcloud.com/",
        )

        fun isSupportedSocialUrl(url: String): Boolean {
            val l = url.lowercase()
            return SOCIAL_HOSTS.any { l.contains(it) }
        }

        fun detectService(url: String): String {
            val l = url.lowercase()
            return when {
                l.contains("youtube.com") || l.contains("youtu.be") -> "YouTube"
                l.contains("facebook.com") || l.contains("fb.watch") || l.contains("fb.com") -> "Facebook"
                l.contains("instagram.com") || l.contains("instagr.am") -> "Instagram"
                l.contains("tiktok.com") -> "TikTok"
                l.contains("twitter.com") || l.contains("x.com") || l.contains("t.co/") -> "X"
                l.contains("reddit.com") || l.contains("redd.it") -> "Reddit"
                l.contains("pinterest.") || l.contains("pin.it") -> "Pinterest"
                l.contains("vimeo.com") -> "Vimeo"
                l.contains("dailymotion.com") -> "Dailymotion"
                l.contains("threads.net") -> "Threads"
                l.contains("soundcloud.com") -> "SoundCloud"
                else -> "Web"
            }
        }
    }
}
