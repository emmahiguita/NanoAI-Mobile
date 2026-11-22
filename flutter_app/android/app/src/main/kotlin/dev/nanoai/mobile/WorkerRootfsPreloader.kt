package dev.nanoai.mobile

import android.util.Log
import java.io.File

/**
 * Precarga acotada de librerías compartidas del rootfs y entorno nativo para `:nanoshell`.
 *
 * QUÉ HACE: prepara el set crítico de `.so` versionadas que `apt` y `Xvnc` requieren
 * cuando caen al fallback `dlopen()` y construye las variables `NANO_ROOTFS`/`LD_PRELOAD`.
 * POR QUÉ: mantiene `NanoshellWorkerService.kt` por debajo de 200 líneas (SRP) y evita
 * barrer +300 `.so` del rootfs (lo cual provocaba SIGABRT en el linker de Android).
 */
internal object WorkerRootfsPreloader {
    private const val TAG = "nanoshell-worker"

    private val criticalLibs = listOf(
        "libc++_shared.so", "libandroid-support.so", "libffi.so", "libcharset.so",
        "libz.so.1", "libz.so", "libbz2.so.1.0", "liblzma.so.5", "libzstd.so.1",
        "liblz4.so", "libxxhash.so.0", "libpng16.so", "libbrotlicommon.so", "libbrotlidec.so",
        "libiconv.so", "libpcre2-8.so", "libfreetype.so",
        "libcrypto.so.3", "libcrypto.so", "libssl.so.3", "libssl.so",
        "libgpg-error.so", "libgcrypt.so",
        "libnettle.so.8", "libhogweed.so.6",
        "libidn2.so", "libidn2.so.0", "libunistring.so", "libunistring.so.5", "libunistring.so.2",
        "libtasn1.so", "libp11-kit.so", "libgnutls.so",
        "libncursesw.so.6", "libreadline.so.8",
        "libXau.so.6", "libXau.so",
        "libXdmcp.so.6", "libXdmcp.so",
        "libxcb.so.1", "libxcb.so",
        "libX11.so.6", "libX11.so",
        "libXext.so.6", "libXext.so",
        "libXrender.so.1", "libXrender.so",
        "libpixman-1.so.0", "libpixman-1.so",
        "libfontenc.so.1", "libfontenc.so",
        "libxfont2.so.2", "libxfont2.so",
        "libxkbfile.so.1", "libxkbfile.so",
        "libexpat.so.1", "libexpat.so",
        "libfontconfig.so.1", "libfontconfig.so",
        "libandroid-shmem.so", "libcairo.so.2", "libcairo.so",
        "libGLdispatch.so.0", "libGLdispatch.so",
        "libOpenGL.so.0", "libOpenGL.so",
        "libGLX.so.0", "libGLX.so",
        "libGL.so.1", "libGL.so",
        "libEGL.so.1", "libEGL.so",
    )

    /** Carga únicamente el set crítico de `.so` desde `usr/lib` del rootfs. */
    fun preload(filesDir: String) {
        var libDir = File(filesDir, "nano/usr/lib")
        if (!libDir.exists()) libDir = File(filesDir, "usr/lib")
        if (libDir.exists()) {
            libDir.listFiles()?.forEach { file ->
                if (file.name.contains(".so.")) {
                    val target = File(libDir, file.name.substringBefore(".so.") + ".so")
                    if (!target.exists()) {
                        try { file.copyTo(target) } catch (_: Exception) {}
                    }
                }
            }
        }

        val loaded = mutableSetOf<String>()
        var failed = 0
        for (lib in criticalLibs) {
            val file = File(libDir, lib)
            if (!file.exists()) continue
            val before = loaded.size
            try {
                val canonical = file.canonicalPath
                if (loaded.add(canonical)) System.load(canonical)
            } catch (_: Throwable) {
                // Esperado para libs GPU en el worker sin GPU.
            }
            if (loaded.size == before) failed++
        }
        if (failed > 0) {
            Log.w(TAG, "preload set crítico: $failed/${criticalLibs.size} sin cargar (worker sin GPU)")
        }
        Log.i(TAG, "preload de libs rootfs completado (${libDir.path}, ${loaded.size} libs)")
    }

    /** Completa variables nativas requeridas por daemons detached sin pisar valores existentes. */
    fun withNativeRuntimeEnv(
        envPairs: List<String>,
        filesDir: String,
        nativeDir: String,
    ): List<String> {
        val out = envPairs.toMutableList()
        fun hasKey(key: String): Boolean = out.any { it.startsWith("$key=") }
        val rootfs = File(filesDir, "nano/usr").absolutePath
        if (!hasKey("NANO_ROOTFS")) out.add("NANO_ROOTFS=$rootfs")
        if (!hasKey("NANO_NATIVE_LIB_DIR")) out.add("NANO_NATIVE_LIB_DIR=$nativeDir")
        if (!hasKey("LD_PRELOAD")) out.add("LD_PRELOAD=$nativeDir/libnanoroot.so")
        return out
    }

    /** Publica fallo atómicamente escribiendo `worker_rc_` al final como barrera. */
    fun publishTaskFailure(directory: String, taskId: String, code: Int, reason: String) {
        for ((prefix, content) in listOf("worker_out_" to "", "worker_err_" to reason, "worker_rc_" to "$code")) {
            val target = File(directory, "$prefix$taskId")
            val temporary = File(directory, "$prefix$taskId.tmp")
            temporary.writeText(content)
            check(temporary.renameTo(target)) { "Could not publish task result" }
        }
    }
}
