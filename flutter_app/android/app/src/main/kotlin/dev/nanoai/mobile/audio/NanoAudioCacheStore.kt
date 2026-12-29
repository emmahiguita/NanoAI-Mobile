package dev.nanoai.mobile.audio

import android.content.Context
import android.net.Uri
import androidx.annotation.OptIn
import androidx.media3.common.util.UnstableApi
import androidx.media3.database.StandaloneDatabaseProvider
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.datasource.cache.CacheDataSource
import androidx.media3.datasource.cache.LeastRecentlyUsedCacheEvictor
import androidx.media3.datasource.cache.NoOpCacheEvictor
import androidx.media3.datasource.cache.SimpleCache
import androidx.media3.exoplayer.offline.Download
import androidx.media3.exoplayer.offline.DownloadManager
import androidx.media3.exoplayer.scheduler.Requirements
import java.io.File
import java.util.concurrent.Executors

/**
 * QUÉ HACE:
 * Administra los dos almacenes independientes de Media3 para Nano Audio Core:
 * 1. `streamCache` (LRU de 512 MB en `cacheDir`) para streaming adaptativo con reuso inmediato.
 * 2. `offlineCache` (`NoOpCacheEvictor` en `filesDir`) para descargas offline persistentes.
 *
 * CÓMO FUNCIONA:
 * - Encadena `offlineCache` (solo lectura) → `streamCache` → `DefaultDataSource` para que cualquier
 *   pista descargada arranque con 0 bytes de red incluso en modo avión.
 * - Valida `isAuthorizedUri` bloqueando dominios de YouTube para cumplir sus políticas.
 *
 * POR QUÉ EXISTE:
 * Evita corrupción por múltiples instancias de `SimpleCache` y separa caché temporal vs offline (< 199 líneas).
 */
@OptIn(UnstableApi::class)
internal object NanoAudioCacheStore {

    private const val STREAM_CACHE_BYTES = 512L * 1024L * 1024L

    @Volatile private var dbProvider: StandaloneDatabaseProvider? = null
    @Volatile private var streamCacheInst: SimpleCache? = null
    @Volatile private var offlineCacheInst: SimpleCache? = null
    @Volatile private var downloadManagerInst: DownloadManager? = null

    private fun database(context: Context): StandaloneDatabaseProvider =
        dbProvider ?: synchronized(this) {
            dbProvider ?: StandaloneDatabaseProvider(context.applicationContext).also { dbProvider = it }
        }

    /** Caché temporal LRU (512 MB) para streaming eficiente de fuentes autorizadas. */
    fun streamCache(context: Context): SimpleCache =
        streamCacheInst ?: synchronized(this) {
            streamCacheInst ?: SimpleCache(
                File(context.applicationContext.cacheDir, "nano_audio_stream_cache"),
                LeastRecentlyUsedCacheEvictor(STREAM_CACHE_BYTES),
                database(context),
            ).also { streamCacheInst = it }
        }

    /** Almacén persistente (`NoOpCacheEvictor`) exclusivo para descargas offline explícitas. */
    fun offlineCache(context: Context): SimpleCache =
        offlineCacheInst ?: synchronized(this) {
            offlineCacheInst ?: SimpleCache(
                File(context.applicationContext.filesDir, "nano_offline_audio"),
                NoOpCacheEvictor(),
                database(context),
            ).also { offlineCacheInst = it }
        }

    /** Construye la cadena de lectura: primero offline local, luego caché LRU, luego red. */
    fun playbackDataSourceFactory(context: Context): DataSource.Factory {
        val app = context.applicationContext
        val upstream = DefaultDataSource.Factory(app)
        val streamLayer = CacheDataSource.Factory()
            .setCache(streamCache(app))
            .setUpstreamDataSourceFactory(upstream)
            .setFlags(CacheDataSource.FLAG_IGNORE_CACHE_ON_ERROR)
        return CacheDataSource.Factory()
            .setCache(offlineCache(app))
            .setUpstreamDataSourceFactory(streamLayer)
            .setCacheWriteDataSinkFactory(null)
            .setFlags(CacheDataSource.FLAG_IGNORE_CACHE_ON_ERROR)
    }

    /** Singleton `DownloadManager` de Media3: permite Wi-Fi y datos móviles por defecto (`setWifiOnly` opcional). */
    fun downloadManager(context: Context): DownloadManager =
        downloadManagerInst ?: synchronized(this) {
            downloadManagerInst ?: run {
                val app = context.applicationContext
                DownloadManager(
                    app,
                    database(app),
                    offlineCache(app),
                    DefaultDataSource.Factory(app),
                    Executors.newFixedThreadPool(2),
                ).apply {
                    maxParallelDownloads = 2
                    minRetryCount = 5
                    requirements = Requirements(Requirements.NETWORK)
                }.also { downloadManagerInst = it }
            }
        }

    /** Permite solo archivos locales o URLs públicas autorizadas (nunca YouTube ni hosts privados/SSRF). */
    fun isAuthorizedUri(rawUrl: String): Boolean {
        val uri = runCatching { Uri.parse(rawUrl.trim()) }.getOrNull() ?: return false
        val scheme = uri.scheme?.lowercase() ?: return false
        if (scheme == "file" || scheme == "content") return true
        if (scheme != "https" && scheme != "http") return false
        val host = uri.host?.lowercase()?.removePrefix("[")?.removeSuffix("]") ?: return false
        if (host.isEmpty() || isPrivateOrLoopbackHost(host)) return false
        val forbidden = listOf("youtube.com", "youtu.be", "googlevideo.com", "youtube-nocookie.com")
        return forbidden.none { host == it || host.endsWith(".$it") }
    }

    private fun isPrivateOrLoopbackHost(h: String): Boolean =
        h == "localhost" || h == "::1" || h == "::" || h == "0.0.0.0" ||
            h.endsWith(".localhost") || h.endsWith(".local") ||
            h.startsWith("127.") || h.startsWith("10.") || h.startsWith("192.168.") ||
            h.startsWith("169.254.") || h.startsWith("fc") || h.startsWith("fd") || h.startsWith("fe80:") ||
            Regex("^172\\.(1[6-9]|2\\d|3[01])\\.").containsMatchIn(h)

    /** Lee el catálogo de descargas persistentes desde `DownloadIndex` de Media3. */
    fun listDownloads(context: Context): List<Map<String, Any>> {
        val list = mutableListOf<Map<String, Any>>()
        downloadManager(context).downloadIndex.getDownloads().use { cursor ->
            while (cursor.moveToNext()) {
                val d = cursor.download
                list.add(
                    mapOf(
                        "id" to d.request.id,
                        "url" to d.request.uri.toString(),
                        "state" to downloadStateLabel(d.state),
                        "percent" to d.percentDownloaded.toDouble(),
                        "bytesDownloaded" to d.bytesDownloaded,
                    ),
                )
            }
        }
        return list
    }

    private fun downloadStateLabel(state: Int): String = when (state) {
        Download.STATE_COMPLETED -> "completed"
        Download.STATE_DOWNLOADING -> "downloading"
        Download.STATE_QUEUED -> "queued"
        Download.STATE_STOPPED -> "stopped"
        Download.STATE_FAILED -> "failed"
        else -> "other"
    }
}
