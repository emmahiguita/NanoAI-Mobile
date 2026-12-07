package dev.nanoai.mobile.channels

import android.content.ContentResolver
import android.content.Context
import android.net.Uri
import android.os.Environment
import android.util.Log
import java.io.File
import java.io.FileInputStream
import java.io.InputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * QUÉ HACE: Escanea raíces de almacenamiento legibles en Android buscando modelos
 * locales (`gguf`, `safetensors`, `onnx`) y valida la cabecera binaria GGUF.
 *
 * CÓMO FUNCIONA: Descubre aliases primarios, carpetas externas de la app y puntos de
 * montaje bajo `/storage` y `/mnt`, recorre cada raíz mediante BFS acotado por
 * [MAX_ENTRIES] y [SCAN_TIMEOUT_MS] y deduplica por ruta canónica.
 *
 * POR QUÉ EXISTE: Separa el escaneo directo del sistema de archivos y la validación
 * estructural GGUF fuera de [ModelStorageChannelHandler] para cumplir SRP y `< 200` líneas.
 */
internal object ModelStorageFileScanner {
    private const val TAG = "ModelStorage"
    private const val GGUF_HEADER_BYTES = 24
    private val GGUF_MAGIC = "GGUF".toByteArray(Charsets.US_ASCII)

    const val MAX_ENTRIES = 20_000
    const val SCAN_TIMEOUT_MS = 10_000L
    val MODEL_EXTENSIONS = setOf("gguf", "safetensors", "onnx")

    /** Recorre todas las raíces legibles deduplicando por ruta canónica. */
    fun walkAllReadableRoots(context: Context): List<Map<String, Any?>> {
        val seen = LinkedHashSet<String>()
        val out = ArrayList<Map<String, Any?>>()
        for (root in scanRoots(context)) {
            val canonical = canonicalOrAbsolute(root)
            if (!seen.add(canonical)) continue
            out.addAll(walkFileTree(root, seen))
        }
        return out
    }

    /** Valida magic, versión y contadores de un documento SAF `.gguf` sin cargarlo. */
    fun isGgufUri(contentResolver: ContentResolver, uri: Uri): Boolean = try {
        val pfd = contentResolver.openFileDescriptor(uri, "r") ?: return false
        pfd.use { fd -> FileInputStream(fd.fileDescriptor).use(::hasValidGgufHeader) }
    } catch (_: Exception) {
        false
    }

    /** Valida la cabecera estructural mínima de un archivo `.gguf` en disco. */
    fun isGgufFile(file: File): Boolean {
        if (file.length() < GGUF_HEADER_BYTES) return false
        return try {
            file.inputStream().use(::hasValidGgufHeader)
        } catch (_: Exception) {
            false
        }
    }

    private fun scanRoots(context: Context): List<File> {
        val roots = ArrayList<File>()
        roots.add(Environment.getExternalStorageDirectory())
        roots.add(File("/sdcard"))
        roots.add(File("/storage/self/primary"))
        roots.add(File("/storage/emulated/0"))

        context.getExternalFilesDirs(null).filterNotNull().forEach(roots::add)
        context.getExternalMediaDirs().filterNotNull().forEach(roots::add)

        listReadableChildren(File("/storage"), roots)
        listReadableChildren(File("/mnt"), roots)

        return roots.filter { it.exists() && it.canRead() }
            .distinctBy(::canonicalOrAbsolute)
    }

    private fun listReadableChildren(parent: File, out: MutableList<File>) {
        try {
            parent.listFiles()
                ?.filter { it.exists() && it.canRead() }
                ?.forEach(out::add)
        } catch (_: Exception) {
            // Algunos dispositivos restringen el listado de /storage o /mnt.
        }
    }

    private fun walkFileTree(
        root: File,
        seenPaths: MutableSet<String>,
    ): List<Map<String, Any?>> {
        val out = ArrayList<Map<String, Any?>>()
        val queue = ArrayDeque<File>().apply { add(root) }
        val deadline = System.currentTimeMillis() + SCAN_TIMEOUT_MS
        var visited = 0

        while (queue.isNotEmpty() && visited < MAX_ENTRIES &&
            System.currentTimeMillis() < deadline
        ) {
            val dir = queue.removeFirst()
            val children = try {
                dir.listFiles()
            } catch (e: Exception) {
                Log.w(TAG, "listFiles falló en ${dir.absolutePath}: ${e.message}")
                null
            } ?: continue

            for (child in children) {
                if (visited >= MAX_ENTRIES) break
                visited++
                if (child.isDirectory) {
                    queue.addLast(child)
                    continue
                }
                if (!seenPaths.add(canonicalOrAbsolute(child))) continue

                val name = child.name
                val ext = name.substringAfterLast('.', "").lowercase()
                if (ext !in MODEL_EXTENSIONS) continue

                val magicOk = if (ext == "gguf") isGgufFile(child) else true
                if (ext == "gguf" && !magicOk) {
                    Log.w(TAG, "extensión .gguf sin magic GGUF: ${child.absolutePath}")
                }
                out.add(
                    mapOf(
                        "name" to name,
                        "sizeBytes" to child.length(),
                        "path" to child.absolutePath,
                        "format" to ext,
                        "magicOk" to magicOk,
                    ),
                )
            }
        }
        return out
    }

    private fun canonicalOrAbsolute(file: File): String = try {
        file.canonicalPath
    } catch (_: Exception) {
        file.absolutePath
    }

    private fun hasValidGgufHeader(input: InputStream): Boolean {
        val header = ByteArray(GGUF_HEADER_BYTES)
        var offset = 0
        while (offset < header.size) {
            val count = input.read(header, offset, header.size - offset)
            if (count <= 0) return false
            offset += count
        }
        if (!header.copyOfRange(0, 4).contentEquals(GGUF_MAGIC)) return false
        val data = ByteBuffer.wrap(header).order(ByteOrder.LITTLE_ENDIAN)
        val version = data.getInt(4)
        val tensorCount = data.getLong(8)
        val metadataCount = data.getLong(16)
        return version in 1..3 && tensorCount > 0 && metadataCount > 0
    }
}
