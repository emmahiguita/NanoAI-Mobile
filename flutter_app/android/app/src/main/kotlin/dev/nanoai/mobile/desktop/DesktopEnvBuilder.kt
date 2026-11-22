package dev.nanoai.mobile.desktop

import android.util.Log
import java.io.File
import java.nio.file.Files
import java.nio.file.Paths
import java.nio.file.StandardCopyOption
import java.util.concurrent.TimeUnit

/**
 * Constructor de entorno POSIX/X11, validación ELF, compilación de esquemas GLib
 * y utilidades seguras de archivos para la sesión de escritorio Nano.
 */
object DesktopEnvBuilder {
    private const val TAG = "desktop-env"

    /**
     * Construye las variables de entorno base compartidas por Xvnc, Openbox y apps GTK.
     */
    fun baseEnv(usrDir: File, display: String): MutableMap<String, String> {
        val lib = "${usrDir.absolutePath}/lib"
        val libCan = "${usrDir.canonicalPath}/lib"
        val libAlt = usrDir.path.replace("/data/user/0/", "/data/data/") + "/lib"
        val ldPath = listOf(lib, libCan, libAlt, "/system/lib64", "/system/lib")
            .distinct().joinToString(":")

        val tmpDir = File(usrDir, "tmp").also { it.mkdirs() }
        val homeDir = File(usrDir.parentFile, "home").also { it.mkdirs() }
        val configDir = File(homeDir, ".config").also { it.mkdirs() }
        val stateDir = File(homeDir, ".local/state").also { it.mkdirs() }

        return mutableMapOf(
            "PREFIX" to usrDir.absolutePath,
            "HOME" to homeDir.absolutePath,
            "XDG_CONFIG_HOME" to configDir.absolutePath,
            "XDG_STATE_HOME" to stateDir.absolutePath,
            "TMPDIR" to tmpDir.absolutePath,
            "PATH" to "${usrDir.absolutePath}/bin:${usrDir.absolutePath}/libexec:/system/bin",
            "LD_LIBRARY_PATH" to ldPath,
            "DISPLAY" to display,
            "XDG_RUNTIME_DIR" to tmpDir.absolutePath,
            // Termux no incluye es_ES.UTF-8; usar en_US.UTF-8 evita caída a locale "C".
            "LANG" to "en_US.UTF-8",
            "LANGUAGE" to "es",
            "TERM" to "xterm-256color",
            "SHELL" to "${usrDir.absolutePath}/bin/bash",
            "NANO_ROOTFS" to usrDir.absolutePath,
            "GSETTINGS_SCHEMA_DIR" to "${usrDir.absolutePath}/share/glib-2.0/schemas",
            "XDG_DATA_HOME" to "${homeDir.absolutePath}/.local/share",
            "XDG_DATA_DIRS" to "${homeDir.absolutePath}/.local/share:${usrDir.absolutePath}/share",
            "GIO_EXTRA_MODULES" to "${usrDir.absolutePath}/lib/gio/modules",
            "XCURSOR_SIZE" to "28",
            "FONTCONFIG_PATH" to "${usrDir.absolutePath}/etc/fonts",
            "FONTCONFIG_FILE" to "${usrDir.absolutePath}/etc/fonts/fonts.conf",
        )
    }

    /** Elimina sockets y locks X11 residuales antes de iniciar Xvnc. */
    fun cleanX11Runtime(tmpDir: File) {
        try {
            tmpDir.listFiles()?.forEach { f ->
                if (f.name.startsWith(".X") || f.name.contains("lock") || f.name == "dbus-session.sock") {
                    safeDelete(tmpDir, f)
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "cleanX11: ${e.message}")
        }
    }

    /**
     * Crea `files/nano/tmp -> usr/tmp` para que libnanoroot resuelva `/tmp/.X11-unix`.
     */
    fun ensureTmpLink(tmpDir: File) {
        val nanoDir = tmpDir.parentFile ?: return
        val nanoTmp = File(nanoDir, "tmp")
        try {
            if (!nanoTmp.exists()) {
                Files.createSymbolicLink(nanoTmp.toPath(), Paths.get(tmpDir.absolutePath))
                Log.i(TAG, "tmp link creado: ${nanoTmp.path} -> ${tmpDir.path}")
            }
        } catch (e: Exception) {
            Log.w(TAG, "tmp link falló: ${e.message}")
        }
    }

    /** Borra [target] solo si reside estrictamente dentro de [base]. */
    fun safeDelete(base: File, target: File) {
        try {
            val basePath = base.canonicalFile.toPath()
            val targetPath = target.canonicalFile.toPath()
            if (!targetPath.startsWith(basePath)) return
            if (target.isDirectory && !Files.isSymbolicLink(target.toPath())) {
                if (target.name == ".X11-unix") target.deleteRecursively()
                return
            }
            Files.deleteIfExists(target.toPath())
        } catch (e: Exception) {
            Log.w(TAG, "safeDelete ${target.name}: ${e.message}")
        }
    }

    /**
     * Compila `gschemas.compiled` si falta, destruyendo el proceso si excede 3s
     * para evitar procesos zombi o `IllegalThreadStateException`.
     */
    fun ensureGlibSchemas(usrDir: File) {
        try {
            val schemaDir = File(usrDir, "share/glib-2.0/schemas")
            val compiled = File(schemaDir, "gschemas.compiled")
            if (compiled.exists() && compiled.length() > 0L) return

            val compileBin = File(usrDir, "bin/glib-compile-schemas")
            if (!compileBin.exists()) return

            compileBin.setExecutable(true, false)
            val lib = File(usrDir, "lib").absolutePath
            val pb = ProcessBuilder(compileBin.absolutePath, schemaDir.absolutePath)
            pb.environment()["LD_LIBRARY_PATH"] = "$lib:/system/lib64:/system/lib"
            val proc = pb.start()
            val finished = proc.waitFor(3, TimeUnit.SECONDS)
            if (!finished) {
                proc.destroyForcibly()
                Log.w(TAG, "glib-compile-schemas timeout (3s) — proceso destruido")
            } else {
                Log.i(TAG, "glib-compile-schemas ejecutado: exit=${proc.exitValue()}")
            }
        } catch (e: Exception) {
            Log.w(TAG, "ensureGlibSchemas: ${e.message}")
        }
    }

    /** Verifica los primeros 4 bytes (`\x7FELF`) para descartar scripts shebang. */
    fun isElf(file: File): Boolean {
        if (!file.exists() || !file.isFile) return false
        return try {
            val magic = ByteArray(4)
            file.inputStream().use { ins ->
                var off = 0
                while (off < magic.size) {
                    val n = ins.read(magic, off, magic.size - off)
                    if (n < 0) return false
                    off += n
                }
            }
            magic[0] == 0x7F.toByte() && magic[1] == 'E'.code.toByte() &&
                magic[2] == 'L'.code.toByte() && magic[3] == 'F'.code.toByte()
        } catch (e: Exception) {
            Log.w(TAG, "isElf(${file.name}): ${e.message}")
            false
        }
    }

    /** Escritura atómica (con fallback REPLACE_EXISTING) normalizando saltos LF. */
    fun writeManagedText(target: File, content: String) {
        target.parentFile?.mkdirs()
        val temporary = File(target.parentFile, ".${target.name}.nano-tmp")
        val normalized = content.replace("\r\n", "\n")
        temporary.writeBytes(normalized.toByteArray(Charsets.UTF_8))
        try {
            Files.move(
                temporary.toPath(),
                target.toPath(),
                StandardCopyOption.ATOMIC_MOVE,
                StandardCopyOption.REPLACE_EXISTING,
            )
        } catch (_: Exception) {
            Files.move(
                temporary.toPath(),
                target.toPath(),
                StandardCopyOption.REPLACE_EXISTING,
            )
        }
    }
}
