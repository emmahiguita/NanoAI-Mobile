package dev.nanoai.mobile

import android.util.Log
import java.io.BufferedOutputStream
import java.io.File
import java.io.FileOutputStream
import java.security.MessageDigest
import java.util.concurrent.TimeUnit

/**
 * Extracción de archivos `.deb` (contenedor `ar` + descompresión `xz` + `tar`)
 * y utilidades de verificación/permisos en el rootfs.
 *
 * Responsabilidad única (SRP): encapsula la manipulación binaria de archivos y
 * el workaround de ejecución vía `/system/bin/linker(64)` para Android 10+ (W^X).
 */
internal object DebArchiveExtractor {

    /** Calcula el hash SHA-256 en hexadecimal minúsculas de [file]. */
    fun sha256(file: File): String {
        val md = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buf = ByteArray(64 * 1024)
            var n: Int
            while (input.read(buf).also { n = it } > 0) md.update(buf, 0, n)
        }
        return md.digest().joinToString("") { "%02x".format(it) }
    }

    /** Candidatos del binario `xz` ordenados por preferencia. */
    fun xzBinaryCandidates(baseDir: File, usrDir: File): List<File> = listOf(
        File(baseDir, "xz"),
        File(usrDir, "bin/xz"),
        File("/system/bin/xz"),
    )

    /**
     * Descomprime [xzBytes] en [outFile] usando el binario [xzBin] a través de
     * `/system/bin/linker(64)` cuando el binario vive fuera de `/system/`.
     * Se comparte entre [extractDeb] y [DebPostinstRunner] para evitar duplicar
     * la gestión de `ProcessBuilder`, timeout y limpieza de procesos hijos.
     */
    fun decompressXzToFile(
        baseDir: File,
        usrDir: File,
        xzBin: File,
        xzBytes: ByteArray,
        outFile: File,
        timeoutMs: Long,
        logLabel: String,
    ): Boolean {
        xzBin.setExecutable(true)
        val xzTemp = File.createTempFile("nanoapt_", ".xz", baseDir)
        val errFile = File.createTempFile("nanoapt_", ".stderr", baseDir)
        var proc: Process? = null
        return try {
            xzTemp.writeBytes(xzBytes)
            val pb = ProcessBuilder(
                "/system/bin/sh",
                "-c",
                "${execCmd(xzBin.absolutePath)} -d -c \"${xzTemp.absolutePath}\"",
            )
            pb.directory(baseDir)
            pb.redirectOutput(outFile)
            pb.redirectError(errFile)
            val env = pb.environment()
            env["PREFIX"] = usrDir.absolutePath
            env["PATH"] = "${usrDir.absolutePath}/bin:/system/bin"
            env["LD_LIBRARY_PATH"] = "${usrDir.absolutePath}/lib"
            proc = pb.start()
            if (!proc.waitFor(timeoutMs, TimeUnit.MILLISECONDS)) {
                proc.destroyForcibly()
                Log.w(DebRepoCatalog.TAG, "$logLabel ${xzBin.absolutePath} timeout")
                return false
            }
            val rc = proc.exitValue()
            if (rc == 0 && outFile.length() > 0) return true
            val errText = errFile.takeIf { it.exists() && it.length() > 0 }?.readText()?.trim()
            Log.w(
                DebRepoCatalog.TAG,
                "$logLabel ${xzBin.absolutePath} rc=$rc outSize=${outFile.length()} err=${errText?.take(400)}",
            )
            false
        } catch (e: Exception) {
            proc?.destroyForcibly()
            Log.w(DebRepoCatalog.TAG, "$logLabel ${xzBin.absolutePath} falló: ${e.message}")
            false
        } finally {
            xzTemp.delete()
            errFile.delete()
        }
    }

    /**
     * Extrae `data.tar.xz` de [deb] hacia [baseDir] y retorna los bytes de
     * `control.tar.xz` (o vacío si no existe, o `null` si falla la extracción).
     */
    fun extractDeb(baseDir: File, usrDir: File, deb: File, pkg: String, version: String): ByteArray? {
        val members = parseArMembers(deb.readBytes(), pkg) ?: return null
        val dataXz = members.first
        val controlXz = members.second

        for (xzBin in xzBinaryCandidates(baseDir, usrDir)) {
            if (!xzBin.exists()) continue
            val tarFile = File.createTempFile("nanoapt_", ".tar", baseDir)
            try {
                if (decompressXzToFile(baseDir, usrDir, xzBin, dataXz, tarFile, 120_000, pkg)) {
                    val count = TarExtractor.extract(tarFile, baseDir, stripComponents = 5)
                    DebRootfsRepair.fixTruncatedNames(usrDir)
                    Log.i(DebRepoCatalog.TAG, "$pkg extraído vía ProcessBuilder/${xzBin.name} (v$version, $count entradas)")
                    return controlXz ?: ByteArray(0)
                }
            } finally {
                tarFile.delete()
            }
        }

        // Vía 2: fallback a XzDecoder en Kotlin puro (sin subprocesos ni execve).
        val tarFile = File.createTempFile("nanoapt_", ".tar", baseDir)
        return try {
            try {
                BufferedOutputStream(FileOutputStream(tarFile)).use { tarOut ->
                    XzDecoder.decompressToStream(dataXz, tarOut)
                }
            } catch (e: XzDecoder.XzException) {
                Log.w(DebRepoCatalog.TAG, "$pkg XzDecoder falló: ${e.message}")
                return null
            }
            val count = try {
                TarExtractor.extract(tarFile, baseDir, stripComponents = 5)
            } catch (e: Exception) {
                Log.w(DebRepoCatalog.TAG, "$pkg TarExtractor falló: ${e.message}")
                return null
            }
            DebRootfsRepair.chmodBinaries(usrDir)
            DebRootfsRepair.fixTruncatedNames(usrDir)
            Log.i(DebRepoCatalog.TAG, "$pkg extraído vía XzDecoder (v$version, $count entradas)")
            controlXz ?: ByteArray(0)
        } finally {
            tarFile.delete()
        }
    }

    /** Parsea el contenedor `ar` de un `.deb` y devuelve `(data.tar.xz, control.tar.xz)`. */
    private fun parseArMembers(bytes: ByteArray, pkg: String): Pair<ByteArray, ByteArray?>? {
        if (bytes.size < 8 || String(bytes, 0, 8) != "!<arch>\n") {
            Log.e(DebRepoCatalog.TAG, "$pkg no es un .deb válido")
            return null
        }
        var dataXz: ByteArray? = null
        var controlXz: ByteArray? = null
        var i = 8
        while (i + 60 <= bytes.size) {
            if (bytes[i + 58] != 0x60.toByte() || bytes[i + 59] != 0x0A.toByte()) {
                Log.e(DebRepoCatalog.TAG, "$pkg header ar corrupto en offset $i")
                return null
            }
            val name = String(bytes, i, 16).trim().trimEnd('/')
            val size = String(bytes, i + 48, 10).trim().toIntOrNull() ?: break
            val payloadStart = i + 60
            if (payloadStart + size > bytes.size) break
            val payload = bytes.copyOfRange(payloadStart, payloadStart + size)
            if (name == "data.tar.xz") dataXz = payload
            else if (name == "control.tar.xz") controlXz = payload
            i = payloadStart + size + (size % 2)
        }
        if (dataXz == null) {
            Log.e(DebRepoCatalog.TAG, "$pkg sin data.tar.xz")
            return null
        }
        return dataXz to controlXz
    }

    /** Invoca binarios fuera de `/system/` mediante `/system/bin/linker(64)` (evita bloqueo W^X). */
    private fun execCmd(binPath: String): String {
        if (binPath.startsWith("/system/")) return "\"$binPath\""
        val linker = if (android.os.Process.is64Bit()) "/system/bin/linker64" else "/system/bin/linker"
        return "\"$linker\" \"$binPath\""
    }
}
