package dev.nanoai.mobile

import android.util.Log
import java.io.File

/**
 * Utilidades de reparación del rootfs tras extraer paquetes `.deb`.
 *
 * Responsabilidad única (SRP): ajustar permisos ejecutables, crear copias `.so`
 * sin sufijo de versión y corregir nombres truncados de `lib-dynload` en Android <= 12.
 */
internal object DebRootfsRepair {

    /** Crea copias `.so` sin sufijo de versión cuando el enlazador dinámico las requiere. */
    fun ensureSoSymlinks(usrDir: File) {
        val libDir = File(usrDir, "lib")
        libDir.listFiles()?.forEach { f ->
            if (f.name.contains(".so.") && !f.name.endsWith(".so")) {
                val baseName = f.name.substringBefore(".so.") + ".so"
                val target = File(libDir, baseName)
                if (!target.exists()) {
                    try {
                        f.copyTo(target)
                        Log.i(DebRepoCatalog.TAG, "Symlink/Copy creado: ${f.name} -> $baseName")
                    } catch (e: Exception) {
                        Log.w(DebRepoCatalog.TAG, "SymlinkCopy falló: ${f.name} -> ${e.message}")
                    }
                }
            }
        }
    }

    /** Otorga permiso de ejecución a todos los archivos regulares bajo `usr/bin`. */
    fun chmodBinaries(usrDir: File) {
        val binDir = File(usrDir, "bin")
        if (!binDir.isDirectory) return
        binDir.listFiles()?.forEach { file -> if (file.isFile) file.setExecutable(true, false) }
    }

    /** Repara los nombres de `lib-dynload` que `readdir` trunca a `-linux-andro` en Android 12 o anterior. */
    fun fixTruncatedNames(usrDir: File) {
        val dynload = File(usrDir, "lib/python3.14/lib-dynload")
        if (!dynload.isDirectory) return
        val truncated = dynload.listFiles()?.filter {
            it.isFile && it.name.endsWith("-linux-andro") && !it.name.endsWith(".so")
        } ?: return
        for (f in truncated) {
            val fixed = File(dynload, "${f.name}d.so")
            if (!fixed.exists()) {
                f.copyTo(fixed)
                Log.i(DebRepoCatalog.TAG, "fixTruncated: ${f.name} -> ${fixed.name}")
            }
        }
    }
}
