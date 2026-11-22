package dev.nanoai.mobile

import android.content.Context
import java.io.File

/**
 * Localiza e instala el binario nativo del motor (`nanortime`) desde los assets del APK.
 *
 * Responsabilidad única (SRP): resolver la ruta candidata del asset en el APK,
 * obtener su tamaño real y delegar la extracción atómica a [EngineBinaryInstaller]
 * dentro de una ruta validada por [SecurePathPolicy].
 */
internal object EngineBinaryAssetLocator {

    /** Rutas candidatas donde Flutter/Gradle puede empaquetar el binario en el APK. */
    private val ASSET_CANDIDATES = listOf(
        "flutter_assets/assets/bin/nanortime",
        "assets/bin/nanortime",
    )

    /**
     * Extrae de forma síncrona el binario `nanortime` hacia `nano/engine/nanortime`.
     *
     * @param context Contexto Android para acceder a `AssetManager`.
     * @param appFilesDir Directorio privado `filesDir` de la aplicación.
     * @param pathPolicy Política de seguridad que impide path traversal fuera de `nano`.
     * @return Archivo ejecutable listo en disco.
     * @throws IllegalStateException Si el asset no existe en el APK.
     */
    fun extractEngineBlocking(
        context: Context,
        appFilesDir: File,
        pathPolicy: SecurePathPolicy,
    ): File {
        val engineDir = File(appFilesDir, "nano/engine")
        val dest = pathPolicy.requireInsideNanoFiles(
            File(engineDir, "nanortime"),
            "engineBinary",
        )
        val (assetPath, assetSize) = findEngineAsset(context)
            ?: throw IllegalStateException(
                "asset nanortime no encontrado en el APK (¿assets/bin/ en pubspec?)"
            )
        return EngineBinaryInstaller.install(context.assets, assetPath, assetSize, dest)
    }

    /**
     * Busca el primer asset válido de `nanortime` y estima su longitud en bytes.
     *
     * Primero intenta `openFd` (O(1) sin leer el stream, válido cuando el asset no está
     * comprimido en el APK). Si está comprimido, abre el stream y consulta `available()`.
     */
    private fun findEngineAsset(context: Context): Pair<String, Long>? {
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
                    // Probar siguiente ruta candidata si ésta no existe en el APK.
                }
            }
        }
        return null
    }
}
