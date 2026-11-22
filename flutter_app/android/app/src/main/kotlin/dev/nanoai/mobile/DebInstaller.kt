package dev.nanoai.mobile

import android.util.Log
import java.io.File

/**
 * Instalador directo de paquetes Termux (`.deb`) — alternativa sin `apt`.
 *
 * Orquesta las cuatro piezas especializadas bajo arquitectura limpia:
 * - [DebRepoCatalog]: índices remotos, descargas HTTP y resolución BFS.
 * - [DebDpkgStatusStore]: lectura, validación y actualización de `dpkg/status`.
 * - [DebArchiveExtractor]: verificación SHA256 y extracción `ar/xz/tar`.
 * - [DebPostinstRunner]: ejecución diferida de `postinst` (dependencias primero).
 */
class DebInstaller(
    private val baseDir: File,
    private val usrDir: File,
    private val spawnWorker: (binaryPath: String, argv: List<String>, env: Map<String, String>, taskId: String) -> Int,
) {
    companion object {
        private const val TAG = DebRepoCatalog.TAG

        /** Paquetes mínimos para escritorio VNC funcional. */
        val DESKTOP_PACKAGES: List<String> = DebRepoCatalog.DESKTOP_PACKAGES
    }

    private val statusStore = DebDpkgStatusStore(usrDir)

    /** Instala [targets] y sus dependencias desde los repositorios Termux. */
    fun install(targets: List<String>, onProgress: (String, Int) -> Unit): Boolean {
        if (dev.nanoai.mobile.BuildConfig.PLAY_STORE_BUILD) {
            Log.w(TAG, "Instalación dinámica de paquetes desactivada en Google Play Edition")
            onProgress("disabled_in_play_edition", 0)
            return false
        }
        return try {
            onProgress("index", 5)
            var index = DebRepoCatalog.fetchAllIndexes(baseDir, forceRefresh = false)
            if (targets.any { it !in index }) {
                Log.i(TAG, "Paquete objetivo falta en el índice cacheado -> Forzando descarga fresca")
                index = DebRepoCatalog.fetchAllIndexes(baseDir, forceRefresh = true)
            }
            onProgress("index", 10)
            if (index.isEmpty()) {
                Log.e(TAG, "índices vacíos")
                return false
            }

            val installed = statusStore.validatedInstalledForInstall()
            val toInstall = DebRepoCatalog.resolveInstallOrder(
                targets,
                index,
                installed,
                statusStore.bootstrapPackages,
            ) ?: return false

            Log.i(TAG, "instalar (${toInstall.size}): ${toInstall.take(10)}...")
            val pkgsDir = File(baseDir, "pkgs").apply { mkdirs() }
            val postinsts = mutableListOf<Pair<String, ByteArray>>()
            var done = 0
            for (pkg in toInstall) {
                val info = index[pkg] ?: run {
                    Log.e(TAG, "$pkg no está en el índice")
                    return false
                }
                val deb = ensureVerifiedDeb(pkgsDir, pkg, info, done, toInstall.size, onProgress) ?: return false
                val control = DebArchiveExtractor.extractDeb(baseDir, usrDir, deb, pkg, info.version) ?: run {
                    Log.e(TAG, "fallo extracción $pkg")
                    return false
                }
                statusStore.writeInstalled(pkg, info.version)
                installed.add(pkg)
                if (control.isNotEmpty()) postinsts.add(pkg to control)
                done++
                onProgress("install $pkg", 50 + done * 50 / toInstall.size)
            }

            val notInstalled = targets.filter { it !in installed }
            if (notInstalled.isNotEmpty()) {
                Log.e(TAG, "instalación incompleta — faltan: $notInstalled")
                return false
            }

            // Los postinst se ejecutan en orden inverso al BFS (dependencias primero).
            for ((pkg, control) in postinsts.asReversed()) {
                onProgress("postinst $pkg", 90)
                if (!DebPostinstRunner.runPostinst(baseDir, usrDir, spawnWorker, control, pkg)) {
                    Log.e(TAG, "$pkg postinst falló — paquete marcado reintentable")
                    statusStore.removePackages(listOf(pkg))
                    return false
                }
            }
            onProgress("done", 100)
            true
        } catch (e: Exception) {
            Log.e(TAG, "install falló: $e")
            false
        }
    }

    /** Instala el escritorio VNC mínimo y verifica librerías críticas en disco. */
    fun installGraphical(onProgress: (String, Int) -> Unit): Boolean {
        val libDir = File(usrDir, "lib")
        val hasExpat = File(libDir, "libexpat.so.1").exists() || File(libDir, "libexpat.so").exists()
        val hasFontcfg = File(libDir, "libfontconfig.so.1").exists() || File(libDir, "libfontconfig.so").exists()
        val hasXcb = libDir.listFiles()?.any { it.name.startsWith("libxcb.so") } == true
        val hasXkbcomp = File(usrDir, "bin/xkbcomp").exists()
        val hasGl = File(libDir, "libGL.so.1").exists() || File(libDir, "libGL.so").exists()

        if (!hasExpat || !hasFontcfg || !hasXcb || !hasXkbcomp || !hasGl) {
            Log.i(TAG, "Forzando actualización limpia de paquetes gráficos de Termux")
            statusStore.removePackages(DESKTOP_PACKAGES + "opengl")
        }
        val evdev = File(usrDir, "share/X11/xkb/rules/evdev")
        if (!evdev.exists() || evdev.length() < 200) {
            Log.i(TAG, "Reglas XKB inválidas — forzando reinstall de xkeyboard-config")
            statusStore.removePackages(listOf("xkeyboard-config"))
        }
        val ok = install(DESKTOP_PACKAGES, onProgress)
        if (ok) DebRootfsRepair.ensureSoSymlinks(usrDir)
        return ok
    }

    private fun ensureVerifiedDeb(
        pkgsDir: File,
        pkg: String,
        info: DebPkgInfo,
        done: Int,
        total: Int,
        onProgress: (String, Int) -> Unit,
    ): File? {
        val deb = File(pkgsDir, "$pkg.deb")
        onProgress("download $pkg", 10 + done * 40 / total)
        if (!deb.exists() || deb.length() < 1000) {
            if (!DebRepoCatalog.download(info.repo.poolBase + info.filename, deb)) {
                Log.e(TAG, "fallo descarga $pkg")
                return null
            }
        }
        if (info.sha256.isNotEmpty()) {
            var actual = DebArchiveExtractor.sha256(deb)
            if (!actual.equals(info.sha256, ignoreCase = true)) {
                Log.w(TAG, "$pkg SHA256 mismatch — reintentando descarga")
                deb.delete()
                if (DebRepoCatalog.download(info.repo.poolBase + info.filename, deb)) {
                    actual = DebArchiveExtractor.sha256(deb)
                }
                if (!actual.equals(info.sha256, ignoreCase = true)) {
                    Log.e(TAG, "$pkg SHA256 mismatch")
                    deb.delete()
                    return null
                }
            }
        }
        return deb
    }
}
