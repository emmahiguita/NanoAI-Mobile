package dev.nanoai.mobile

import android.util.Log
import java.io.File

/**
 * Almacén de estado `var/lib/dpkg/status` para paquetes Termux instalados.
 *
 * Responsabilidad única (SRP): leer, validar contra los binarios/librerías
 * realmente presentes en disco, limpiar entradas obsoletas y registrar nuevos
 * paquetes sin mezclar red ni descompresión.
 */
internal class DebDpkgStatusStore(private val usrDir: File) {
    private val statusFile: File
        get() = File(usrDir, "var/lib/dpkg/status")

    /** Paquetes del bootstrap inicial validados contra disco (calculado una vez). */
    val bootstrapPackages: Set<String> by lazy {
        val pkgs = readInstalledStatus().toMutableSet()
        val libDir = File(usrDir, "lib")
        val binDir = File(usrDir, "bin")
        if (!File(binDir, "Xvnc").exists()) pkgs.remove("tigervnc")
        if (!File(binDir, "openbox").exists()) pkgs.remove("openbox")
        if (!File(libDir, "libandroid-support.so").exists()) pkgs.remove("libandroid-support")
        if (!File(libDir, "libpng16.so").exists()) pkgs.remove("libpng")
        if (!File(libDir, "libbrotlidec.so").exists()) {
            pkgs.remove("libbrotli")
            pkgs.remove("brotli")
        }
        if (libDir.listFiles()?.any { it.name.startsWith("libxcb.so") } != true) pkgs.remove("libxcb")
        Log.i(DebRepoCatalog.TAG, "bootstrap validado: ${pkgs.size} paquetes verdaderamente en disco")
        pkgs
    }

    /** Lee los nombres de paquetes declarados en `var/lib/dpkg/status`. */
    fun readInstalledStatus(): Set<String> {
        val status = statusFile
        if (!status.exists()) return emptySet()
        val out = mutableSetOf<String>()
        for (para in status.readText().split("\n\n")) {
            for (line in para.lines()) {
                if (line.startsWith("Package: ")) {
                    out.add(line.removePrefix("Package: ").trim())
                    break
                }
            }
        }
        return out
    }

    /**
     * Devuelve el conjunto de paquetes instalados depurado contra archivos críticos
     * en disco para forzar reinstalación si faltan binarios o librerías X11/fontconfig.
     */
    fun validatedInstalledForInstall(): MutableSet<String> {
        val installed = readInstalledStatus().toMutableSet()
        val binDir = File(usrDir, "bin")
        val libDir = File(usrDir, "lib")
        if (!File(binDir, "Xvnc").exists()) installed.remove("tigervnc")
        if (!File(binDir, "openbox").exists()) installed.remove("openbox")
        if (!hasLib(libDir, "libfontconfig")) installed.remove("fontconfig")
        if (!hasLib(libDir, "libexpat")) installed.remove("libexpat")
        return installed
    }

    /** Elimina párrafos completos de `status` cuyos nombres pertenezcan a [packages]. */
    fun removePackages(packages: Collection<String>) {
        val status = statusFile
        if (!status.exists()) return
        val names = packages.toSet()
        val kept = status.readText()
            .split(Regex("\n{2,}"))
            .filterNot { paragraph ->
                paragraph.lineSequence().any { line ->
                    line.startsWith("Package: ") && line.removePrefix("Package: ").trim() in names
                }
            }
            .filter { it.isNotBlank() }
        status.writeText(kept.joinToString("\n\n", postfix = "\n"))
    }

    /** Registra [pkg] con [version] en `var/lib/dpkg/status` en formato dpkg. */
    fun writeInstalled(pkg: String, version: String) {
        val status = statusFile
        status.parentFile?.mkdirs()
        val entry = "\nPackage: $pkg\n" +
            "Status: install ok installed\n" +
            "Version: $version\n" +
            "Architecture: aarch64\n\n"
        status.appendText(entry)
        Log.i(DebRepoCatalog.TAG, "status actualizado: $pkg=$version")
    }

    private fun hasLib(libDir: File, baseName: String): Boolean =
        File(libDir, "$baseName.so.1").exists() || File(libDir, "$baseName.so").exists()
}
