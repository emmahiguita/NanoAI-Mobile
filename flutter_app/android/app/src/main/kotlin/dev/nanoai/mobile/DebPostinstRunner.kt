package dev.nanoai.mobile

import android.util.Log
import java.io.BufferedInputStream
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileInputStream
import java.util.UUID

/**
 * Ejecutor diferido de scripts `postinst` contenidos en `control.tar.xz`.
 *
 * Responsabilidad única (SRP): descomprimir el tarball de control reutilizando
 * [DebArchiveExtractor.decompressXzToFile], extraer `postinst`, traducir el
 * prefijo de Termux al rootfs local y lanzarlo mediante el worker nativo.
 */
internal object DebPostinstRunner {
    private const val TERMUX_PREFIX = "/data/data/com.termux/files/usr"

    /**
     * Ejecuta el `postinst` de [pkg] si existe dentro de [controlXz].
     * @return `true` si no hay `postinst` o si terminó con código 0.
     */
    fun runPostinst(
        baseDir: File,
        usrDir: File,
        spawnWorker: (binaryPath: String, argv: List<String>, env: Map<String, String>, taskId: String) -> Int,
        controlXz: ByteArray,
        pkg: String,
    ): Boolean {
        val controlTarBytes = decompressControlTar(baseDir, usrDir, controlXz, pkg) ?: return false
        val postinst = extractPostinstBytes(baseDir, controlTarBytes, pkg) ?: return true

        return try {
            val scriptFile = File.createTempFile("nanoapt_postinst_", ".sh", baseDir)
            try {
                // Los postinsts de Termux hardcodean /data/data/com.termux/files/usr;
                // se reescribe antes de ejecutar para que utilidades como dbus-uuidgen no aborten.
                val rewritten = String(postinst, Charsets.UTF_8).replace(TERMUX_PREFIX, usrDir.absolutePath)
                scriptFile.writeBytes(rewritten.toByteArray(Charsets.UTF_8))
                scriptFile.setExecutable(true)

                val sh = listOf(File("/system/bin/sh"), File(usrDir, "bin/sh")).firstOrNull { it.exists() }
                if (sh == null) {
                    Log.e(DebRepoCatalog.TAG, "$pkg sin intérprete sh disponible")
                    return false
                }
                val envMap = mapOf(
                    "PREFIX" to usrDir.absolutePath,
                    "DPKG_ROOT" to baseDir.absolutePath,
                    "DPKG_ADMINDIR" to "${usrDir.absolutePath}/var/lib/dpkg",
                    "HOME" to File(baseDir, "home").absolutePath,
                    "PATH" to "${usrDir.absolutePath}/bin:/system/bin",
                    "LD_LIBRARY_PATH" to "${usrDir.absolutePath}/lib",
                )
                val taskId = "post_${UUID.randomUUID()}"
                val filesDir = baseDir.parentFile ?: return false
                spawnWorker(sh.absolutePath, listOf(sh.name, scriptFile.absolutePath, "configure"), envMap, taskId)
                val rcFile = File(filesDir, "worker_rc_$taskId")
                var waited = 0
                while (!rcFile.exists() && waited < 60_000) {
                    Thread.sleep(500)
                    waited += 500
                }
                val exitCode = rcFile.takeIf { it.exists() }?.readText()?.trim()?.toIntOrNull() ?: -1
                rcFile.delete()
                Log.i(DebRepoCatalog.TAG, "$pkg postinst rc=$exitCode")
                exitCode == 0
            } finally {
                scriptFile.delete()
            }
        } catch (e: Exception) {
            Log.w(DebRepoCatalog.TAG, "$pkg postinst error: ${e.message}")
            false
        }
    }

    private fun decompressControlTar(baseDir: File, usrDir: File, controlXz: ByteArray, pkg: String): ByteArray? {
        val xzBin = DebArchiveExtractor.xzBinaryCandidates(baseDir, usrDir).firstOrNull { it.exists() }
        if (xzBin != null) {
            val outFile = File.createTempFile("nanoapt_ctrl_", ".tar", baseDir)
            try {
                if (DebArchiveExtractor.decompressXzToFile(baseDir, usrDir, xzBin, controlXz, outFile, 30_000, "$pkg control")) {
                    return outFile.readBytes()
                }
            } finally {
                outFile.delete()
            }
        }
        return try {
            ByteArrayOutputStream().use { out ->
                XzDecoder.decompressToStream(controlXz, out)
                out.toByteArray()
            }
        } catch (e: Exception) {
            Log.w(DebRepoCatalog.TAG, "$pkg control XzDecoder falló: ${e.message}")
            null
        }
    }

    private fun extractPostinstBytes(baseDir: File, controlTarBytes: ByteArray, pkg: String): ByteArray? =
        try {
            val tarFile = File.createTempFile("nanoapt_ctrltar_", ".tar", baseDir)
            try {
                tarFile.writeBytes(controlTarBytes)
                extractScriptFromTar(tarFile, "postinst")
            } finally {
                tarFile.delete()
            }
        } catch (e: Exception) {
            Log.w(DebRepoCatalog.TAG, "$pkg control tar corrupto: ${e.message}")
            null
        }

    /** Extrae un script por nombre exacto desde un archivo `.tar` sin comprimir. */
    private fun extractScriptFromTar(tarFile: File, scriptName: String): ByteArray? {
        return try {
            BufferedInputStream(FileInputStream(tarFile), 65_536).use { stream ->
                val header = ByteArray(512)
                while (true) {
                    var read = 0
                    while (read < 512) {
                        val n = stream.read(header, read, 512 - read)
                        if (n < 0) return null
                        read += n
                    }
                    if (header.all { it == 0.toByte() }) return null
                    val name = String(header, 0, 100).trimEnd('\u0000')
                    val sizeStr = String(header, 124, 12).trimEnd('\u0000').trim()
                    val size = if (sizeStr.isNotEmpty()) sizeStr.toLong(8) else 0L
                    val found = name == "./$scriptName" || name == scriptName || name.endsWith("/$scriptName")
                    val paddedSize = ((512L + size + 511) / 512 * 512) - 512
                    if (found && size in 1..1_000_000) {
                        val sz = size.toInt()
                        val buf = ByteArray(sz)
                        read = 0
                        while (read < sz) {
                            val n = stream.read(buf, read, sz - read)
                            if (n < 0) break
                            read += n
                        }
                        return buf.copyOf(read)
                    }
                    var remaining = paddedSize
                    val skipBuf = ByteArray(8192)
                    while (remaining > 0) {
                        val n = stream.read(skipBuf, 0, minOf(remaining, skipBuf.size.toLong()).toInt())
                        if (n < 0) break
                        remaining -= n
                    }
                }
            }
            null
        } catch (e: Exception) {
            Log.w(DebRepoCatalog.TAG, "extractScript $scriptName: ${e.message}")
            null
        }
    }
}
