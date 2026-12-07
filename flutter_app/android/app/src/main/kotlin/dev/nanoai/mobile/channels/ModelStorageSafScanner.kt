package dev.nanoai.mobile.channels

import android.content.ContentResolver
import android.net.Uri
import android.provider.DocumentsContract
import android.util.Log

/**
 * QUÉ HACE: Recorre un árbol autorizado mediante Storage Access Framework (SAF)
 * para localizar archivos de modelos compatibles (`gguf`, `safetensors`, `onnx`).
 *
 * CÓMO FUNCIONA: Ejecuta una búsqueda BFS acotada por tiempo y número de entradas
 * consultando [ContentResolver], filtra por extensión y delega la validación de
 * cabecera GGUF a [ModelStorageFileScanner.isGgufUri].
 *
 * POR QUÉ EXISTE: Aísla el recorrido sobre `DocumentsContract` fuera de
 * [ModelStorageChannelHandler] para mantener el canal enfocado en permisos y IPC.
 */
internal object ModelStorageSafScanner {
    private const val TAG = "ModelStorage"

    /** Recorre el árbol SAF desde [root] devolviendo metadatos sin copiar archivos. */
    fun walkTree(contentResolver: ContentResolver, root: Uri): List<Map<String, Any?>> {
        val out = ArrayList<Map<String, Any?>>()
        val queue = ArrayDeque<Uri>().apply { add(root) }
        val deadline = System.currentTimeMillis() + ModelStorageFileScanner.SCAN_TIMEOUT_MS
        var visited = 0

        while (queue.isNotEmpty() && visited < ModelStorageFileScanner.MAX_ENTRIES &&
            System.currentTimeMillis() < deadline
        ) {
            val dir = queue.removeFirst()
            val children = try {
                contentResolver.query(dir, null, null, null, null)
            } catch (e: Exception) {
                Log.w(TAG, "query falló en $dir: ${e.message}")
                null
            } ?: continue

            children.use { cursor ->
                while (cursor.moveToNext() && visited < ModelStorageFileScanner.MAX_ENTRIES) {
                    visited++
                    val nameIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
                    val mimeIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_MIME_TYPE)
                    val docIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
                    if (nameIdx < 0 || docIdx < 0) continue

                    val name = cursor.getString(nameIdx) ?: continue
                    val mime = if (mimeIdx >= 0) cursor.getString(mimeIdx) ?: "" else ""
                    val docId = cursor.getString(docIdx) ?: continue
                    val childUri = DocumentsContract.buildDocumentUriUsingTree(dir, docId)

                    if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                        queue.addLast(childUri)
                        continue
                    }

                    val ext = name.substringAfterLast('.', "").lowercase()
                    if (ext !in ModelStorageFileScanner.MODEL_EXTENSIONS) continue

                    val sizeIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_SIZE)
                    val size = if (sizeIdx >= 0) cursor.getLong(sizeIdx) else -1L
                    val magicOk = if (ext == "gguf") {
                        ModelStorageFileScanner.isGgufUri(contentResolver, childUri)
                    } else {
                        true
                    }
                    if (ext == "gguf" && !magicOk) {
                        Log.w(TAG, "extensión .gguf sin magic GGUF: $name")
                    }

                    out.add(
                        mapOf(
                            "name" to name,
                            "sizeBytes" to size,
                            "uri" to childUri.toString(),
                            "format" to ext,
                            "magicOk" to magicOk,
                        ),
                    )
                }
            }
        }
        return out
    }
}
