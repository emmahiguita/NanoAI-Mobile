package dev.nanoai.mobile

import android.os.ParcelFileDescriptor
import android.util.Log

/**
 * Almacén seguro de descriptores SAF (`ParcelFileDescriptor`) transferidos por Binder.
 *
 * QUÉ HACE: adopta el FD de un modelo GGUF/SAF y devuelve `/proc/self/fd/N` para que
 * los hijos del worker (`nanortime`) lo abran con `mmap` sin copiar gigabytes.
 * POR QUÉ: cierra el FD previo cuando se reabre el mismo URI evitando fugas de descriptores.
 */
internal class WorkerModelFdStore {
    private val modelFds = mutableMapOf<String, Int>()

    /** Transfiere propiedad del FD al worker y devuelve su ruta `/proc/self/fd/N`. */
    fun register(uri: String, pfd: ParcelFileDescriptor): String? {
        return try {
            val fd = pfd.detachFd()
            synchronized(modelFds) {
                modelFds[uri]?.let { old ->
                    try { ParcelFileDescriptor.adoptFd(old).close() } catch (_: Throwable) {}
                }
                modelFds[uri] = fd
            }
            val path = "/proc/self/fd/$fd"
            Log.i("nanoshell-worker", "openFd $uri -> $path")
            path
        } catch (e: Throwable) {
            Log.e("nanoshell-worker", "openFd falló: $e")
            null
        }
    }
}
