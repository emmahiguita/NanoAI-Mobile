package dev.nanoai.mobile.channels

import android.app.Activity
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * QUÉ HACE: Administra las operaciones del catálogo privado de Nano (`copyToCatalog` y
 * `listCatalog`) invocadas desde el canal `com.nanoai/share`.
 *
 * CÓMO FUNCIONA: Delega copias potencialmente pesadas a [CatalogCopyJob] fuera del
 * hilo principal y enumera únicamente los archivos dentro de `filesDir/nano/catalog`.
 *
 * POR QUÉ EXISTE: Mantiene la gestión de biblioteca local separada del despacho de
 * intents y WhatsApp en [ShareChannelHandler].
 */
internal object ShareCatalogHelper {
    private val CATEGORIES = listOf(
        "productos_servicios",
        "informes",
        "fotos",
        "videos",
        "documentos",
    )

    /** Copia de forma asíncrona un archivo hacia la carpeta privada del catálogo de Nano. */
    fun copyToCatalog(activity: Activity, call: MethodCall, result: MethodChannel.Result) {
        val args = call.arguments as? Map<*, *>
        val source = args?.get("sourcePath") as? String
        if (source.isNullOrBlank()) {
            result.error("empty_path", "Sin archivo de origen", null)
            return
        }
        CatalogCopyJob.submit(
            activity.applicationContext,
            source,
            args["category"]?.toString(),
            result,
        )
    }

    /** Devuelve los metadatos ordenados por fecha de los archivos del catálogo de Nano. */
    fun listCatalog(activity: Activity, result: MethodChannel.Result) {
        try {
            val root = File(activity.filesDir, "nano/catalog").apply { mkdirs() }
            val files = mutableListOf<Map<String, Any>>()
            root.listFiles()?.filter { it.isFile }?.forEach { files += catalogFile(it, "documentos") }
            CATEGORIES.forEach { category ->
                val dir = File(root, category).apply { mkdirs() }
                dir.listFiles()?.filter { it.isFile }?.forEach { files += catalogFile(it, category) }
            }
            result.success(files.sortedByDescending { it["modifiedAtMs"] as Long })
        } catch (e: Exception) {
            result.error(
                "catalog_read_failed",
                "No se pudo leer la biblioteca de Nano: ${e.message}",
                null,
            )
        }
    }

    private fun catalogFile(file: File, category: String): Map<String, Any> = mapOf(
        "name" to file.name,
        "path" to file.absolutePath,
        "category" to category,
        "sizeBytes" to file.length(),
        "modifiedAtMs" to file.lastModified(),
    )
}
