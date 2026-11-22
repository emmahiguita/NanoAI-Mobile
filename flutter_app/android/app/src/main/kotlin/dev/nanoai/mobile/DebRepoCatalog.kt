package dev.nanoai.mobile

import android.util.Log
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

/**
 * Metadatos de un repositorio APT compatible con Termux.
 * @property name Identificador corto del repositorio (main, x11, root).
 * @property indexUrl URL completa del archivo de índice `Packages`.
 * @property poolBase URL base para resolver rutas relativas `Filename`.
 */
data class DebRepo(val name: String, val indexUrl: String, val poolBase: String)

/**
 * Entrada parseada de un paquete dentro del índice `Packages`.
 */
data class DebPkgInfo(
    val name: String,
    val version: String,
    val depends: List<String>,
    val filename: String,
    val sha256: String,
    val repo: DebRepo,
)

/**
 * Catálogo de repositorios Termux, descarga HTTP con User-Agent de `apt`,
 * parseo de índices `Packages` y resolución BFS de dependencias.
 *
 * Responsabilidad única (SRP): todo lo relativo a metadatos remotos y grafo
 * de dependencias vive aquí, separado de la extracción y del registro dpkg.
 */
internal object DebRepoCatalog {
    const val TAG = "deb-installer"

    private val REPO_MAIN = DebRepo(
        "main",
        "https://packages-cf.termux.dev/apt/termux-main/dists/stable/main/binary-aarch64/Packages",
        "https://packages-cf.termux.dev/apt/termux-main/",
    )
    private val REPO_X11 = DebRepo(
        "x11",
        "https://packages-cf.termux.dev/apt/termux-x11/dists/x11/main/binary-aarch64/Packages",
        "https://packages-cf.termux.dev/apt/termux-x11/",
    )
    private val REPO_ROOT = DebRepo(
        "root",
        "https://packages-cf.termux.dev/apt/termux-root/dists/root/stable/binary-aarch64/Packages",
        "https://packages-cf.termux.dev/apt/termux-root/",
    )

    private val ALL_REPOS = listOf(REPO_MAIN, REPO_X11, REPO_ROOT)
    private val UA = mapOf("User-Agent" to "apt/2.7.14 (arm64) (termux)")

    /** Paquetes mínimos para escritorio VNC funcional y apps GTK3 base. */
    val DESKTOP_PACKAGES = listOf(
        "tigervnc", "openbox", "libpng", "brotli", "libandroid-support",
        "libxcb", "libx11", "libxau", "libxdmcp", "libxext", "libxrender",
        "libpixman", "libxfont2", "libxkbfile", "fontconfig", "libexpat",
        "libunistring", "libidn2", "libandroid-shmem", "xkeyboard-config",
        "xorg-xkbcomp", "libglvnd", "mesa", "lxterminal", "dbus", "pcmanfm",
        "feh", "mousepad", "gvfs", "file-roller", "xpdf",
        "hicolor-icon-theme", "adwaita-icon-theme", "librsvg", "libgraphite",
        "tint2", "psmisc", "nano", "curl", "ttf-dejavu", "fribidi",
        "xcb-util", "xcb-util-wm", "libicu", "at-spi2-core", "libepoxy",
        "menu-cache", "libfm-extra", "libxkbcommon", "libwayland", "libsimdutf",
    )

    /** Descarga [url] hacia [dest] usando el User-Agent de apt; limpia parciales si falla. */
    fun download(url: String, dest: File): Boolean {
        var conn: HttpURLConnection? = null
        return try {
            conn = (URL(url).openConnection() as HttpURLConnection).apply {
                UA.forEach { (k, v) -> setRequestProperty(k, v) }
                connectTimeout = 30_000
                readTimeout = 60_000
                instanceFollowRedirects = true
            }
            if (conn.responseCode !in 200..299) {
                Log.e(TAG, "HTTP ${conn.responseCode} para $url")
                false
            } else {
                conn.inputStream.use { input ->
                    dest.outputStream().use { out ->
                        val buf = ByteArray(64 * 1024)
                        var n: Int
                        while (input.read(buf).also { n = it } > 0) out.write(buf, 0, n)
                    }
                }
                true
            }
        } catch (e: Exception) {
            Log.e(TAG, "download $url: $e")
            // Si quedó un .deb parcial (>= 1000 bytes se reusaría), borrarlo.
            if (dest.exists()) dest.delete()
            false
        } finally {
            conn?.disconnect()
        }
    }

    /** Descarga y combina los índices de todos los repositorios (gana el primer repo). */
    fun fetchAllIndexes(baseDir: File, forceRefresh: Boolean = false): Map<String, DebPkgInfo> {
        val merged = mutableMapOf<String, DebPkgInfo>()
        for (repo in ALL_REPOS) {
            val indexFile = File(baseDir, "packages_${repo.name}")
            if (forceRefresh || !indexFile.exists() || indexFile.length() < 10_000) {
                if (!download(repo.indexUrl, indexFile)) {
                    Log.w(TAG, "índice ${repo.name} no disponible, saltando")
                    if (!forceRefresh) continue
                }
            }
            if (indexFile.exists()) {
                val repoIndex = parseIndex(indexFile.readText(), repo)
                Log.i(TAG, "repo ${repo.name}: ${repoIndex.size} paquetes")
                // putIfAbsent conserva la prioridad de ALL_REPOS (main -> x11 -> root).
                for ((name, info) in repoIndex) merged.putIfAbsent(name, info)
            }
        }
        return merged
    }

    /** Parsea un archivo `Packages` separado por párrafos en blanco. */
    private fun parseIndex(text: String, repo: DebRepo): Map<String, DebPkgInfo> {
        val out = mutableMapOf<String, DebPkgInfo>()
        for (para in text.split("\n\n")) {
            var name: String? = null
            var version = ""
            var depends = ""
            var filename = ""
            var sha256 = ""
            for (line in para.lines()) {
                when {
                    line.startsWith("Package: ") -> name = line.removePrefix("Package: ").trim()
                    line.startsWith("Version: ") -> version = line.removePrefix("Version: ").trim()
                    line.startsWith("Depends: ") -> depends = line.removePrefix("Depends: ").trim()
                    line.startsWith("Filename: ") -> filename = line.removePrefix("Filename: ").trim()
                    line.startsWith("SHA256: ") -> sha256 = line.removePrefix("SHA256: ").trim()
                }
            }
            if (name != null && filename.isNotEmpty()) {
                out[name] = DebPkgInfo(name, version, parseDepends(depends), filename, sha256, repo)
            }
        }
        return out
    }

    /** Convierte "a (>= 1.0), b | c" en ["a", "b|c"] preservando alternativas. */
    private fun parseDepends(depends: String): List<String> =
        if (depends.isBlank()) emptyList()
        else depends.split(",").map { it.trim().split(" ")[0] }.filter { it.isNotEmpty() }

    /**
     * Resuelve en BFS los paquetes a instalar a partir de [targets].
     * @return Lista ordenada por descubrimiento o `null` si falta algún objetivo en [index].
     */
    fun resolveInstallOrder(
        targets: List<String>,
        index: Map<String, DebPkgInfo>,
        installed: Set<String>,
        bootPkgs: Set<String>,
    ): List<String>? {
        val toInstall = mutableListOf<String>()
        val seen = mutableSetOf<String>()
        val missing = mutableListOf<String>()
        val queue = ArrayDeque(targets)
        while (queue.isNotEmpty()) {
            val pkg = queue.removeFirst()
            if (!seen.add(pkg)) continue
            val info = index[pkg]
            if (info == null) {
                Log.w(TAG, "pkg no encontrado en índices: $pkg")
                missing.add(pkg)
                continue
            }
            if (pkg !in installed && pkg !in bootPkgs) toInstall.add(pkg)
            for (dep in info.depends) {
                val alt = dep.split("|").map { it.trim() }.firstOrNull { index.containsKey(it) }
                if (alt != null) {
                    if (alt !in installed && alt !in bootPkgs && alt !in seen) queue.addLast(alt)
                } else {
                    // Puede ser paquete virtual (Provides); se registra sin abortar.
                    Log.w(TAG, "dep sin resolver en índices: $dep (de $pkg)")
                }
            }
        }
        if (missing.isNotEmpty()) {
            Log.e(TAG, "instalación abortada — objetivos ausentes del índice: $missing")
            return null
        }
        return toInstall
    }
}
