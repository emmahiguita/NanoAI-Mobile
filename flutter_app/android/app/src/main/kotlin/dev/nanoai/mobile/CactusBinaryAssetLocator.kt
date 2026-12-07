package dev.nanoai.mobile

import android.content.Context
import android.system.Os
import java.io.File

/**
 * Localiza e instala el binario nativo de Cactus (`cactus`) desde los assets del APK.
 *
 * Responsabilidad única (SRP): extraer de forma atómica el ejecutable ARM64 de Cactus
 * hacia `nano/engine/cactus` con verificación SHA-256 mediante [EngineBinaryInstaller]
 * dentro de una ruta validada por [SecurePathPolicy].
 */
internal object CactusBinaryAssetLocator {

    /** Rutas candidatas donde Flutter empaqueta el binario cactus en el APK. */
    private val ASSET_CANDIDATES = listOf(
        "flutter_assets/assets/bin/cactus",
        "assets/bin/cactus",
    )

    /**
     * Extrae de forma síncrona el binario `cactus` hacia `nano/engine/cactus`.
     *
     * @param context Contexto Android para acceder a `AssetManager`.
     * @param appFilesDir Directorio privado `filesDir` de la aplicación.
     * @param pathPolicy Política de seguridad para validar la ruta dentro de `nano`.
     * @return Archivo ejecutable `cactus` listo en disco.
     * @throws IllegalStateException Si el asset no existe en el APK.
     */
    fun extractCactusBlocking(
        context: Context,
        appFilesDir: File,
        pathPolicy: SecurePathPolicy,
    ): File {
        val engineDir = File(appFilesDir, "nano/engine").apply { mkdirs() }
        val dest = pathPolicy.requireInsideNanoFiles(
            File(engineDir, "cactus"),
            "cactusBinary",
        )
        // Reutiliza `libcactus.so` de nativeLibraryDir (único ejecutable bajo SELinux W^X)
        // evitando duplicar 1.56 MB en assets/bin/cactus dentro del APK.
        val nativeCactus = File(context.applicationInfo.nativeLibraryDir, "libcactus.so")
        if (nativeCactus.isFile && nativeCactus.length() > 0L) {
            if (!dest.exists() || dest.length() != nativeCactus.length()) {
                runCatching { dest.delete() }
                val linked = runCatching {
                    Os.symlink(nativeCactus.absolutePath, dest.absolutePath)
                    true
                }.getOrDefault(false)
                if (!linked) {
                    nativeCactus.copyTo(dest, overwrite = true)
                    dest.setExecutable(true, true)
                }
            }
            return dest
        }
        val (assetPath, assetSize) = findCactusAsset(context)
            ?: throw IllegalStateException(
                "libcactus.so ni asset cactus encontrados en el APK",
            )
        return EngineBinaryInstaller.install(context.assets, assetPath, assetSize, dest)
    }

    /**
     * Busca el primer asset válido de `cactus` y estima su longitud en bytes.
     */
    private fun findCactusAsset(context: Context): Pair<String, Long>? {
        for (candidate in ASSET_CANDIDATES) {
            try {
                context.assets.openFd(candidate).use { fd ->
                    return candidate to fd.length
                }
            } catch (_: Throwable) {
                try {
                    context.assets.open(candidate).use { stream ->
                        return candidate to stream.available().toLong()
                    }
                } catch (_: Throwable) {
                    // Continuar al siguiente candidato si no existe
                }
            }
        }
        return null
    }
}
