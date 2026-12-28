package dev.nanoai.mobile.audio

import android.content.ContentUris
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.util.Size
import java.io.File
import java.io.FileOutputStream
import java.security.MessageDigest

/**
 * QUÉ HACE:
 * Escanea toda la música real del teléfono desde `MediaStore` (MP3, M4A, FLAC, OGG, WAV,
 * incluyendo `Music/`, `Download/`, `Music/NanoAI` y carpetas propias del usuario) excluyendo
 * notas de voz cortas o tonos del sistema, y extrae carátulas embebidas en disco.
 *
 * CÓMO FUNCIONA:
 * - Lee título, artista, álbum, carpeta (`BUCKET_DISPLAY_NAME`), género (`GENRE` en API 30+),
 *   duración y tamaño sin bloquear la UI.
 * - Cachea miniaturas (<= 320 px, JPEG q82) en `cacheDir/nano_audio_thumbs/` por hash SHA-256.
 *
 * POR QUÉ EXISTE:
 * Convierte Descargas en un reproductor profesional que reconoce toda tu biblioteca local (SRP).
 */
internal object NanoLocalAudioScanner {

    private const val THUMB_DIR = "nano_audio_thumbs"
    private const val MAX_THUMB_PX = 320
    private const val MIN_MUSIC_DURATION_MS = 15_000L

    fun listNanoAudio(context: Context): List<Map<String, Any>> {
        val result = mutableListOf<Map<String, Any>>()
        val collection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        } else {
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        }
        val projection = buildList {
            add(MediaStore.Audio.Media._ID)
            add(MediaStore.Audio.Media.DISPLAY_NAME)
            add(MediaStore.Audio.Media.TITLE)
            add(MediaStore.Audio.Media.ARTIST)
            add(MediaStore.Audio.Media.ALBUM)
            add(MediaStore.Audio.Media.DURATION)
            add(MediaStore.Audio.Media.SIZE)
            add(MediaStore.Audio.Media.MIME_TYPE)
            add(MediaStore.Audio.Media.DATE_ADDED)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                add(MediaStore.Audio.Media.BUCKET_DISPLAY_NAME)
                add(MediaStore.Audio.Media.RELATIVE_PATH)
            } else {
                add(MediaStore.Audio.Media.DATA)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                add(MediaStore.Audio.Media.GENRE)
            }
        }.toTypedArray()

        val selection = "${MediaStore.Audio.Media.SIZE} > 0 AND (${MediaStore.Audio.Media.IS_MUSIC} != 0 OR ${MediaStore.Audio.Media.DURATION} >= $MIN_MUSIC_DURATION_MS)"
        val excludedPaths = listOf("whatsapp voice notes", "whatsapp audio", "callrec", "recordings", "ringtones", "notifications", "alarms")

        runCatching {
            context.contentResolver.query(collection, projection, selection, null, "${MediaStore.Audio.Media.DATE_ADDED} DESC")?.use { c ->
                val idCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
                val nameCol = c.getColumnIndex(MediaStore.Audio.Media.DISPLAY_NAME)
                val titleCol = c.getColumnIndex(MediaStore.Audio.Media.TITLE)
                val artistCol = c.getColumnIndex(MediaStore.Audio.Media.ARTIST)
                val albumCol = c.getColumnIndex(MediaStore.Audio.Media.ALBUM)
                val durCol = c.getColumnIndex(MediaStore.Audio.Media.DURATION)
                val sizeCol = c.getColumnIndex(MediaStore.Audio.Media.SIZE)
                val mimeCol = c.getColumnIndex(MediaStore.Audio.Media.MIME_TYPE)
                val dateCol = c.getColumnIndex(MediaStore.Audio.Media.DATE_ADDED)
                val bucketCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) c.getColumnIndex(MediaStore.Audio.Media.BUCKET_DISPLAY_NAME) else -1
                val relCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) c.getColumnIndex(MediaStore.Audio.Media.RELATIVE_PATH) else c.getColumnIndex(MediaStore.Audio.Media.DATA)
                val genreCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) c.getColumnIndex(MediaStore.Audio.Media.GENRE) else -1

                while (c.moveToNext() && result.size < 350) {
                    val pathHint = if (relCol >= 0) c.getString(relCol).orEmpty() else ""
                    val lowerPath = pathHint.lowercase()
                    if (excludedPaths.any { lowerPath.contains(it) }) continue

                    val id = c.getLong(idCol)
                    val uri = ContentUris.withAppendedId(collection, id).toString()
                    val size = if (sizeCol >= 0) c.getLong(sizeCol) else 0L
                    val durMs = if (durCol >= 0) c.getLong(durCol).coerceAtLeast(0L) else 0L
                    if (size <= 0L || (durMs in 1 until MIN_MUSIC_DURATION_MS)) continue

                    val displayName = if (nameCol >= 0) c.getString(nameCol).orEmpty() else ""
                    val rawTitle = if (titleCol >= 0) c.getString(titleCol).orEmpty() else ""
                    val rawArtist = if (artistCol >= 0) c.getString(artistCol).orEmpty() else ""
                    val rawAlbum = if (albumCol >= 0) c.getString(albumCol).orEmpty() else ""
                    val rawGenre = if (genreCol >= 0) c.getString(genreCol).orEmpty() else ""
                    val folder = resolveFolderName(if (bucketCol >= 0) c.getString(bucketCol) else null, pathHint)
                    // Solo lee carátula ya cacheada (0ms); nunca bloquea el escaneo con MediaMetadataRetriever.
                    val artPath = existingCachedArtwork(context, uri)

                    result.add(buildMap {
                        put("id", id.toString())
                        put("uri", uri)
                        put("filename", displayName.ifBlank { rawTitle.ifBlank { "audio_$id.mp3" } })
                        put("title", rawTitle.ifBlank { displayName })
                        put("artist", if (rawArtist.equals("<unknown>", true)) "" else rawArtist)
                        put("album", if (rawAlbum.equals("<unknown>", true)) "" else rawAlbum)
                        put("folder", folder)
                        put("genre", rawGenre)
                        put("durationMs", durMs)
                        put("sizeBytes", size)
                        put("mimeType", if (mimeCol >= 0) c.getString(mimeCol).orEmpty() else "audio/mpeg")
                        put("addedAtMs", if (dateCol >= 0) c.getLong(dateCol) * 1000L else 0L)
                        if (artPath != null) put("artworkPath", artPath)
                    })
                }
            }
        }
        return result
    }

    private fun resolveFolderName(bucket: String?, pathHint: String): String {
        val cleanBucket = bucket?.trim().orEmpty()
        if (cleanBucket.isNotEmpty()) return cleanBucket
        val cleanPath = pathHint.trim().trimEnd('/', '\\')
        if (cleanPath.isEmpty()) return "Música"
        val parent = File(cleanPath).parentFile?.name ?: File(cleanPath).name
        return parent.ifBlank { "Música" }
    }

    /** Comprobación instantánea en disco sin decodificar bitmaps durante el escaneo. */
    private fun existingCachedArtwork(context: Context, rawUri: String): String? {
        if (rawUri.isBlank()) return null
        val outFile = File(File(context.cacheDir, THUMB_DIR), "${sha256Short(rawUri)}.jpg")
        return if (outFile.exists() && outFile.length() > 512L) outFile.absolutePath else null
    }

    /** Extrae carátula embebida o miniatura `MediaStore` y la cachea como JPEG compacto. */
    fun extractAndCacheArtwork(context: Context, rawUri: String): String? {
        if (rawUri.isBlank()) return null
        val dir = File(context.cacheDir, THUMB_DIR).apply { mkdirs() }
        val key = sha256Short(rawUri)
        val outFile = File(dir, "$key.jpg")
        if (outFile.exists() && outFile.length() > 512L) return outFile.absolutePath

        val bitmap = decodeEmbeddedBitmap(context, rawUri) ?: return null
        var scaled: Bitmap? = null
        return try {
            scaled = scaleDown(bitmap, MAX_THUMB_PX)
            FileOutputStream(outFile).use { scaled.compress(Bitmap.CompressFormat.JPEG, 82, it) }
            if (outFile.length() > 512L) outFile.absolutePath else { outFile.delete(); null }
        } catch (_: Exception) {
            outFile.delete(); null
        } finally {
            if (scaled != null && scaled !== bitmap) scaled.recycle()
            bitmap.recycle()
        }
    }

    private fun decodeEmbeddedBitmap(context: Context, rawUri: String): Bitmap? {
        val uri = runCatching { Uri.parse(rawUri) }.getOrNull() ?: return null
        val retriever = MediaMetadataRetriever()
        val embedded = try {
            if (uri.scheme.equals("file", true) || rawUri.startsWith("/")) {
                retriever.setDataSource(uri.path ?: rawUri)
            } else {
                retriever.setDataSource(context, uri)
            }
            retriever.embeddedPicture?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }
        } catch (_: Exception) {
            null
        } finally {
            runCatching { retriever.release() }
        }
        if (embedded != null) return embedded
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && uri.scheme.equals("content", true)) {
            return runCatching { context.contentResolver.loadThumbnail(uri, Size(MAX_THUMB_PX, MAX_THUMB_PX), null) }.getOrNull()
        }
        return null
    }

    private fun scaleDown(src: Bitmap, maxPx: Int): Bitmap {
        val maxSide = maxOf(src.width, src.height)
        if (maxSide <= maxPx || maxSide <= 0) return src
        val ratio = maxPx.toFloat() / maxSide
        return Bitmap.createScaledBitmap(src, (src.width * ratio).toInt().coerceAtLeast(1), (src.height * ratio).toInt().coerceAtLeast(1), true)
    }

    private fun sha256Short(input: String): String =
        MessageDigest.getInstance("SHA-256").digest(input.toByteArray()).take(10).joinToString("") { "%02x".format(it) }
}
