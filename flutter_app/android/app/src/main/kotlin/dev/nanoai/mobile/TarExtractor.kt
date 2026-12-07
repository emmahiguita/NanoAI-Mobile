package dev.nanoai.mobile

import java.io.BufferedInputStream
import java.io.ByteArrayInputStream
import java.io.File
import java.io.FileInputStream
import java.io.InputStream
import java.nio.file.Files
import java.nio.file.Paths

/**
 * QUÉ HACE: Extrae archivos tar POSIX ustar (en memoria o en streaming desde disco)
 * hacia un directorio destino preservando directorios, symlinks, hardlinks y permisos.
 *
 * CÓMO FUNCIONA: Unifica las variantes [ByteArray] y [File] sobre un único pipeline de
 * streaming [extractStream] apoyado en [TarHeaderParser], protegiendo contra path
 * traversal y evitando `RandomAccessFile` / `mmap` implícitos en Android.
 *
 * POR QUÉ EXISTE: Elimina la duplicación entre extracción en memoria y en disco (que
 * además perdía nombres largos GNU `'L'` en memoria) manteniendo el archivo `< 200` líneas.
 */
object TarExtractor {

    class TarException(msg: String) : Exception(msg)

    /** Extrae [tarData] en [destRoot] eliminando [stripComponents] directorios prefijo. */
    fun extract(tarData: ByteArray, destRoot: File, stripComponents: Int): Int =
        ByteArrayInputStream(tarData).use { stream ->
            extractStream(stream, destRoot, stripComponents)
        }

    /** Extrae [tarFile] en streaming hacia [destRoot] sin cargar el archivo completo en RAM. */
    fun extract(tarFile: File, destRoot: File, stripComponents: Int): Int =
        BufferedInputStream(FileInputStream(tarFile), 65536).use { stream ->
            extractStream(stream, destRoot, stripComponents)
        }

    private fun extractStream(
        stream: InputStream,
        destRoot: File,
        stripComponents: Int,
    ): Int {
        var count = 0
        val pendingHardlinks = mutableListOf<Pair<File, String>>()
        var pendingLongName: String? = null
        val headerBuf = ByteArray(512)
        val copyBuf = ByteArray(65536)

        while (true) {
            var read = 0
            while (read < 512) {
                val n = stream.read(headerBuf, read, 512 - read)
                if (n < 0) {
                    resolveHardlinks(destRoot, pendingHardlinks)
                    return count
                }
                read += n
            }
            if (TarHeaderParser.allZero(headerBuf, 0, 512)) break

            val header = TarHeaderParser.parse(headerBuf)
            val fullName = pendingLongName ?: if (header.prefix.isNotEmpty()) {
                "${header.prefix}/${header.name}"
            } else {
                header.name
            }
            pendingLongName = null
            val paddedSize = TarHeaderParser.padTo512(header.size)

            if (header.typeFlag == 'L') {
                val longBuf = ByteArray(header.size.toInt())
                readFully(stream, longBuf, longBuf.size)
                pendingLongName = String(longBuf).trimEnd('\u0000')
                skipFully(stream, paddedSize - header.size)
                continue
            }
            if (header.typeFlag == 'x' || header.typeFlag == 'g') {
                skipFully(stream, paddedSize)
                continue
            }

            val relPath = TarHeaderParser.stripPrefix(fullName, stripComponents)
            if (relPath.isEmpty() || relPath == ".") {
                skipFully(stream, paddedSize)
                continue
            }
            val target = File(destRoot, relPath).normalize()
            if (!target.absolutePath.startsWith(destRoot.absolutePath)) {
                skipFully(stream, paddedSize)
                continue
            }

            when (header.typeFlag) {
                '5' -> {
                    if (target.exists() && !target.isDirectory) Files.deleteIfExists(target.toPath())
                    target.mkdirs()
                    target.setReadable(true, false)
                    target.setWritable(true, false)
                    target.setExecutable(true, false)
                    count++
                    if (paddedSize > 0) skipFully(stream, paddedSize)
                }
                '2' -> {
                    extractSymlink(target, header.linkName)
                    count++
                    if (paddedSize > 0) skipFully(stream, paddedSize)
                }
                '1' -> {
                    pendingHardlinks.add(target to header.linkName)
                    count++
                    if (paddedSize > 0) skipFully(stream, paddedSize)
                }
                '0', '\u0000' -> {
                    extractRegularFile(stream, target, header.size, header.mode, copyBuf)
                    count++
                    val pad = paddedSize - header.size
                    if (pad > 0) skipFully(stream, pad)
                }
                else -> if (paddedSize > 0) skipFully(stream, paddedSize)
            }
        }

        resolveHardlinks(destRoot, pendingHardlinks)
        return count
    }

    private fun extractSymlink(target: File, linkName: String) {
        target.parentFile?.mkdirs()
        try {
            if (target.isDirectory) target.deleteRecursively()
            else Files.deleteIfExists(target.toPath())
            Files.createSymbolicLink(target.toPath(), Paths.get(linkName))
        } catch (_: Exception) {
            try {
                target.writeText(linkName)
            } catch (_: Exception) {
                // Fallback best-effort si el FS no permite symlinks.
            }
        }
    }

    private fun extractRegularFile(
        stream: InputStream,
        target: File,
        size: Long,
        mode: Int,
        copyBuf: ByteArray,
    ) {
        target.parentFile?.mkdirs()
        if (target.isDirectory) target.deleteRecursively()
        else if (Files.isSymbolicLink(target.toPath())) Files.deleteIfExists(target.toPath())

        target.outputStream().use { out ->
            var remaining = size
            while (remaining > 0) {
                val chunk = minOf(remaining, copyBuf.size.toLong()).toInt()
                readFully(stream, copyBuf, chunk)
                out.write(copyBuf, 0, chunk)
                remaining -= chunk
            }
        }
        TarHeaderParser.applyMode(target, mode)
    }

    private fun resolveHardlinks(destRoot: File, pendingHardlinks: List<Pair<File, String>>) {
        for ((dest, linkPath) in pendingHardlinks) {
            val src = File(destRoot, linkPath)
            if (src.exists()) {
                dest.parentFile?.mkdirs()
                src.copyTo(dest, overwrite = true)
            }
        }
    }

    private fun readFully(input: InputStream, buf: ByteArray, len: Int) {
        var off = 0
        while (off < len) {
            val n = input.read(buf, off, len - off)
            if (n < 0) throw TarException("EOF inesperado en tar")
            off += n
        }
    }

    private fun skipFully(input: InputStream, n: Long) {
        var remaining = n
        while (remaining > 0) {
            val skipped = input.skip(remaining)
            if (skipped <= 0) {
                val dummy = ByteArray(minOf(remaining, 65536L).toInt())
                val r = input.read(dummy)
                if (r < 0) throw TarException("EOF inesperado en skip de tar")
                remaining -= r
            } else {
                remaining -= skipped
            }
        }
    }
}
