package dev.nanoai.mobile.channels

import android.util.Log
import dev.nanoai.mobile.SecurePathPolicy
import java.io.File
import java.io.FileOutputStream
import java.nio.file.Files
import java.nio.file.Path
import java.nio.file.Paths
import java.util.zip.ZipFile

/**
 * Utilidad de extracción segura del bootstrap de Nano (`extractBootstrap` +
 * reconstrucción de `SYMLINKS.txt`).
 *
 * Se separa de [ExecBinBootstrapDelegate] para aislar la lógica de archivos
 * ZIP, validación contra zip-slip mediante [SecurePathPolicy] y creación de
 * symlinks relativos/absolutos dentro del prefijo destino.
 */
internal object ExecBinBootstrapArchive {
    private const val EXTRACT_BUFFER_BYTES = 64 * 1024
    private const val TAG = "ExecBinChannel"

    /**
     * Descomprime entradas dentro de [destDir] reutilizando un único buffer de 64 KB
     * para evitar miles de asignaciones durante la extracción del bootstrap.
     */
    fun extractBootstrap(
        pathPolicy: SecurePathPolicy,
        zipPath: String,
        destDir: String,
    ): Int {
        val zipFile = pathPolicy.requireInsideNanoFiles(File(zipPath), "zipPath")
        val dest = pathPolicy.requireInsideNanoFiles(File(destDir), "destDir")
        if (!dest.exists()) dest.mkdirs()
        val destPath: Path = dest.toPath().toAbsolutePath().normalize()
        val buffer = ByteArray(EXTRACT_BUFFER_BYTES)
        var count = 0

        ZipFile(zipFile).use { zip ->
            val entries = zip.entries()
            while (entries.hasMoreElements()) {
                val entry = entries.nextElement()
                val targetPath = destPath.resolve(entry.name).normalize()
                if (!targetPath.startsWith(destPath)) continue
                val target = targetPath.toFile()
                if (entry.isDirectory) {
                    target.mkdirs()
                } else {
                    target.parentFile?.mkdirs()
                    zip.getInputStream(entry).use { input ->
                        FileOutputStream(target).use { output ->
                            var len: Int
                            while (input.read(buffer).also { len = it } > 0) {
                                output.write(buffer, 0, len)
                            }
                        }
                    }
                    if (entry.name.startsWith("bin/") ||
                        entry.name.startsWith("usr/bin/") ||
                        entry.name.startsWith("usr/libexec/")) {
                        target.setExecutable(true, false)
                    }
                    count++
                }
            }
            createBootstrapSymlinks(zip, destPath)
        }
        val bashPath = File("$destDir/bin/bash")
        if (bashPath.exists()) bashPath.setExecutable(true, false)
        Log.i(TAG, "extract completo: $count archivos")
        return count
    }

    /** Reconstruye los symlinks declarados en `SYMLINKS.txt` sin salir de [destPath]. */
    private fun createBootstrapSymlinks(zip: ZipFile, destPath: Path) {
        val symEntry = zip.getEntry("SYMLINKS.txt") ?: return
        val symText = zip.getInputStream(symEntry).use { it.readBytes().toString(Charsets.UTF_8) }
        var linksCreated = 0
        for (line in symText.lines()) {
            if (line.isBlank()) continue
            val idx = line.indexOf('\u2190')
            if (idx < 0) continue
            val linkTarget = line.substring(0, idx).trim()
            val linkName = line.substring(idx + 1).trim()
            val linkPath = destPath.resolve(linkName).normalize()
            if (!linkPath.startsWith(destPath)) continue
            var fixedTarget = linkTarget.replace(
                "/data/data/com.termux/files/usr",
                destPath.toString(),
            )
            val t = Paths.get(fixedTarget)
            if (!t.isAbsolute) {
                val isPrefixRel = fixedTarget.startsWith("./") || fixedTarget.startsWith("../")
                val base = if (isPrefixRel) destPath else linkPath.parent ?: destPath
                val resolved = base.resolve(fixedTarget).normalize()
                if (!resolved.startsWith(destPath)) continue
                fixedTarget = resolved.toString()
            }
            linkPath.parent?.toFile()?.mkdirs()
            try {
                Files.deleteIfExists(linkPath)
                Files.createSymbolicLink(linkPath, Paths.get(fixedTarget))
                linksCreated++
            } catch (se: Exception) {
                Log.w(TAG, "symlink fallo $linkName: ${se.message}")
            }
        }
        Log.i(TAG, "symlinks creados: $linksCreated")
    }
}
