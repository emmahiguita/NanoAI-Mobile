package dev.nanoai.mobile.services

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.InputStream
import java.net.URI
import java.nio.charset.StandardCharsets
import java.util.concurrent.TimeUnit

/**
 * Puente nativo hacia yt-dlp, gallery-dl y FFmpeg dentro del entorno Linux de Nano.
 *
 * QUÉ HACE:
 * Ejecuta `yt-dlp --dump-single-json` o `gallery-dl --get-urls` si los binarios
 * están instalados en el rootfs local de Nano (`files/nano/rootfs/usr/bin` o `files/nano/bin`).
 *
 * POR QUÉ:
 * Aprovecha las herramientas CLI reales del entorno Linux de Nano sin bloquear el hilo UI.
 */
object NanoCliMediaExtractor {

    private fun findBinary(context: Context, name: String): File? {
        val root = File(context.filesDir, "nano")
        return listOf(
            File(root, "bin/$name"),
            File(root, "usr/bin/$name"),
            File(root, "home/.local/bin/$name"),
            File(root, "rootfs/usr/bin/$name"),
            File(root, "rootfs/bin/$name"),
        ).firstOrNull { it.isFile && it.canExecute() }
    }

    private fun buildEnv(context: Context): Map<String, String> {
        val root = File(context.filesDir, "nano")
        val usr = File(root, "rootfs/usr")
        val directUsr = File(root, "usr")
        val home = File(root, "home").apply { mkdirs() }
        return mapOf(
            "HOME" to home.absolutePath,
            "TMPDIR" to context.cacheDir.absolutePath,
            "PATH" to "${File(root, "bin").absolutePath}:${File(directUsr, "bin").absolutePath}:${File(home, ".local/bin").absolutePath}:${File(usr, "bin").absolutePath}:/system/bin",
            "LD_LIBRARY_PATH" to "${File(directUsr, "lib").absolutePath}:${File(usr, "lib").absolutePath}:${File(root, "lib").absolutePath}",
            "PYTHONIOENCODING" to "utf-8",
        )
    }

    private fun isSafeHttpUrl(url: String): Boolean {
        val trimmed = url.trim()
        if (trimmed.isEmpty() || trimmed.startsWith("-")) return false
        val uri = runCatching { URI(trimmed) }.getOrNull() ?: return false
        val scheme = uri.scheme?.lowercase()
        return (scheme == "http" || scheme == "https") && !uri.host.isNullOrBlank()
    }

    /** Ejecuta un subproceso drenando stdout/stderr en paralelo antes de waitFor (evita deadlock de 64 KiB). */
    private fun execWithTimeout(context: Context, command: List<String>, timeoutSec: Long): String? {
        val pb = ProcessBuilder(command)
        pb.environment().putAll(buildEnv(context))
        val proc = pb.start()
        val stdoutBuf = ByteArrayOutputStream()
        val outThread = Thread({ readBounded(proc.inputStream, stdoutBuf, 2 * 1024 * 1024) }, "nano-cli-out").apply {
            isDaemon = true
            start()
        }
        val errThread = Thread({ runCatching { proc.errorStream.use { it.copyTo(java.io.OutputStream.nullOutputStream()) } } }, "nano-cli-err").apply {
            isDaemon = true
            start()
        }
        val finished = proc.waitFor(timeoutSec, TimeUnit.SECONDS)
        if (!finished) {
            proc.destroyForcibly()
            return null
        }
        outThread.join(500)
        errThread.join(200)
        return stdoutBuf.toString(StandardCharsets.UTF_8.name())
    }

    private fun readBounded(stream: InputStream, sink: ByteArrayOutputStream, maxBytes: Int) {
        runCatching {
            stream.use { input ->
                val buf = ByteArray(8192)
                var total = 0
                while (true) {
                    val n = input.read(buf)
                    if (n <= 0) break
                    val take = minOf(n, maxBytes - total)
                    if (take > 0) {
                        sink.write(buf, 0, take)
                        total += take
                    }
                }
            }
        }
    }

    fun extractFormats(context: Context, url: String, serviceName: String): List<ResolvedFormatItem> {
        if (!isSafeHttpUrl(url)) return emptyList()
        findBinary(context, "yt-dlp")?.let { bin ->
            val res = runYtDlp(context, bin, url, serviceName)
            if (res.isNotEmpty()) return res
        }
        findBinary(context, "gallery-dl")?.let { bin ->
            val res = runGalleryDl(context, bin, url, serviceName)
            if (res.isNotEmpty()) return res
        }
        return emptyList()
    }

    private fun runYtDlp(context: Context, binary: File, url: String, service: String): List<ResolvedFormatItem> {
        return try {
            val out = execWithTimeout(
                context,
                listOf(
                    binary.absolutePath, "--dump-single-json", "--no-playlist",
                    "--no-warnings", "--socket-timeout", "8", "--", url.trim(),
                ),
                12,
            )?.trim() ?: return emptyList()
            if (!out.startsWith("{")) emptyList() else parseYtDlpJson(JSONObject(out), service)
        } catch (_: Exception) {
            emptyList()
        }
    }

    private fun parseYtDlpJson(json: JSONObject, service: String): List<ResolvedFormatItem> {
        val results = mutableListOf<ResolvedFormatItem>()
        val ts = System.currentTimeMillis().toString().takeLast(6)
        val slug = service.lowercase().replace(Regex("[^a-z0-9]"), "")
        val mediaTitle = json.optString("title", "").trim().takeIf { it.isNotEmpty() }
        val thumb = json.optString("thumbnail", "").trim().takeIf { it.startsWith("http") }
        val dur = json.optString("duration_string", "").trim().takeIf { it.isNotEmpty() }
        val formats = json.optJSONArray("formats") ?: JSONArray()
        for (i in 0 until formats.length()) {
            val f = formats.optJSONObject(i) ?: continue
            val directUrl = f.optString("url", "")
            val ext = f.optString("ext", "").lowercase()
            val protocol = f.optString("protocol", "")
            if (!directUrl.startsWith("http") || protocol.contains("m3u8")) continue
            val vcodec = f.optString("vcodec", "none")
            val acodec = f.optString("acodec", "none")
            val height = f.optInt("height", 0)
            val size = f.optLong("filesize", f.optLong("filesize_approx", -1L)).takeIf { it > 0 }
            if (vcodec != "none" && acodec != "none" && (ext == "mp4" || ext == "webm")) {
                val q = if (height > 0) "${height}p MP4" else "Video ${ext.uppercase()}"
                results.add(ResolvedFormatItem(directUrl, "nano_${slug}_${height.takeIf { it > 0 } ?: "hd"}_$ts.mp4", "video/mp4", "video", q, size, service, thumb, mediaTitle, dur))
            } else if (vcodec == "none" && acodec != "none" && ext in setOf("m4a", "mp3", "webm", "opus")) {
                val abr = f.optInt("abr", 128)
                results.add(ResolvedFormatItem(directUrl, "nano_${slug}_audio_$ts.mp3", "audio/mpeg", "audio", "Audio ${abr}kbps MP3", size, service, thumb, mediaTitle, dur))
            }
        }
        if (thumb != null) {
            results.add(ResolvedFormatItem(thumb, "nano_${slug}_cover_$ts.jpg", "image/jpeg", "image", "Foto / Portada HD", null, service, thumb, mediaTitle, dur))
        }
        return results.distinctBy { it.url }.take(8)
    }

    private fun runGalleryDl(context: Context, binary: File, url: String, service: String): List<ResolvedFormatItem> {
        return try {
            val out = execWithTimeout(
                context,
                listOf(binary.absolutePath, "--get-urls", "--range", "1-8", "--", url.trim()),
                10,
            ) ?: return emptyList()
            val ts = System.currentTimeMillis().toString().takeLast(6)
            val slug = service.lowercase().replace(Regex("[^a-z0-9]"), "")
            out.lineSequence().map { it.trim() }.filter { it.startsWith("http") }
                .mapIndexed { idx, imgUrl ->
                    val isVid = imgUrl.contains(".mp4")
                    ResolvedFormatItem(
                        url = imgUrl,
                        filename = "nano_${slug}_${idx + 1}_$ts.${if (isVid) "mp4" else "jpg"}",
                        mimeType = if (isVid) "video/mp4" else "image/jpeg",
                        kind = if (isVid) "video" else "image",
                        quality = if (isVid) "Video Galería #${idx + 1}" else "Foto HD #${idx + 1}",
                        sourceService = service,
                    )
                }.toList()
        } catch (_: Exception) {
            emptyList()
        }
    }
}
