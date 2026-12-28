package dev.nanoai.mobile.media

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Point
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.provider.DocumentsContract
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.lang.ref.WeakReference

/**
 * QUÉ HACE:
 * Gestiona acceso oficial vía Storage Access Framework (`ACTION_OPEN_DOCUMENT_TREE`) a las
 * carpetas de estados temporales de WhatsApp (`.Statuses`) en Android 11–16, listando fotos y
 * vídeos, generando miniaturas acotadas, abriéndolos y guardándolos en almacenamiento local.
 *
 * CÓMO FUNCIONA:
 * - Persiste las tree URIs concedidas en `SharedPreferences` tras `takePersistableUriPermission`.
 * - Consulta hijos con `DocumentsContract` sin usar `MANAGE_EXTERNAL_STORAGE` ni rutas privadas.
 *
 * POR QUÉ EXISTE:
 * `.Statuses` usa `.nomedia` y queda fuera de `MediaStore`; SAF es la vía oficial (< 199 líneas).
 */
internal object WhatsAppStatusSafReader {
    private const val REQ_STATUS_TREE = 1094
    private const val PREFS = "nano_wa_statuses_saf"
    private const val KEY_TREES = "tree_uris"

    @Volatile private var hostActivityRef: WeakReference<Activity>? = null
    @Volatile private var pendingResult: MethodChannel.Result? = null

    fun attachActivity(activity: Activity) {
        hostActivityRef = WeakReference(activity)
    }

    fun requestFolderAccess(isBusiness: Boolean, result: MethodChannel.Result) {
        val activity = hostActivityRef?.get()
        if (activity == null) {
            result.success(false)
            return
        }
        if (pendingResult != null) {
            result.error("BUSY", "Selector de carpeta ya abierto", null)
            return
        }
        val rel = if (isBusiness) {
            "Android/media/com.whatsapp.w4b/WhatsApp Business/Media/.Statuses"
        } else {
            "Android/media/com.whatsapp/WhatsApp/Media/.Statuses"
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val initial = DocumentsContract.buildDocumentUri(
                    "com.android.externalstorage.documents",
                    "primary:$rel",
                )
                putExtra(DocumentsContract.EXTRA_INITIAL_URI, initial)
            }
        }
        pendingResult = result
        runCatching { activity.startActivityForResult(intent, REQ_STATUS_TREE) }.onFailure {
            pendingResult = null
            result.success(false)
        }
    }

    fun onActivityResult(context: Context, requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQ_STATUS_TREE) return false
        val res = pendingResult
        pendingResult = null
        val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
        if (uri == null) {
            res?.success(false)
            return true
        }
        val granted = runCatching {
            context.contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val next = prefs.getStringSet(KEY_TREES, emptySet()).orEmpty().toMutableSet()
            next.add(uri.toString())
            prefs.edit().putStringSet(KEY_TREES, next).apply()
            true
        }.getOrDefault(false)
        res?.success(granted)
        return true
    }

    fun listStatuses(context: Context): Map<String, Any> {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val saved = prefs.getStringSet(KEY_TREES, emptySet()).orEmpty()
        val persisted = context.contentResolver.persistedUriPermissions
            .filter { it.isReadPermission }.map { it.uri.toString() }.toSet()
        val activeTrees = saved.filter { it in persisted }
        if (activeTrees.isEmpty()) return mapOf("hasPermission" to false, "rows" to emptyList<Any>())

        val rows = mutableListOf<Map<String, Any>>()
        val seen = mutableSetOf<String>()
        for (treeRaw in activeTrees) {
            val treeUri = Uri.parse(treeRaw)
            val docId = runCatching { DocumentsContract.getTreeDocumentId(treeUri) }.getOrNull() ?: continue
            val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, docId)
            val sourceLabel = if (treeRaw.contains("w4b", ignoreCase = true)) "Estado WA Business" else "Estado WhatsApp"
            runCatching {
                context.contentResolver.query(
                    childrenUri,
                    arrayOf(
                        DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                        DocumentsContract.Document.COLUMN_DISPLAY_NAME,
                        DocumentsContract.Document.COLUMN_MIME_TYPE,
                        DocumentsContract.Document.COLUMN_SIZE,
                        DocumentsContract.Document.COLUMN_LAST_MODIFIED,
                    ),
                    null, null, null,
                )?.use { c ->
                    while (c.moveToNext() && rows.size < 160) {
                        val id = c.getString(0).orEmpty()
                        val name = c.getString(1).orEmpty()
                        if (name.startsWith(".") || name.equals(".nomedia", true)) continue
                        val mime = c.getString(2).orEmpty().lowercase()
                        val kind = when {
                            mime.startsWith("image/") -> "image"
                            mime.startsWith("video/") -> "video"
                            else -> continue
                        }
                        val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, id).toString()
                        if (!seen.add(docUri)) continue
                        rows.add(mapOf(
                            "uri" to docUri, "name" to name, "mime" to mime, "kind" to kind,
                            "size" to c.getLong(3), "modified" to c.getLong(4),
                            "generation" to c.getLong(4), "source" to sourceLabel, "isStatus" to true,
                        ))
                    }
                }
            }
        }
        rows.sortByDescending { (it["modified"] as? Long) ?: 0L }
        return mapOf("hasPermission" to true, "rows" to rows)
    }

    fun loadThumbnail(context: Context, rawUri: String, mime: String): ByteArray? {
        val uri = Uri.parse(rawUri)
        val bmp = runCatching {
            DocumentsContract.getDocumentThumbnail(context.contentResolver, uri, Point(320, 320), null)
        }.getOrNull() ?: if (mime.startsWith("video/")) {
            val mmr = MediaMetadataRetriever()
            try { mmr.setDataSource(context, uri); mmr.getFrameAtTime(0) }
            catch (_: Exception) { null }
            finally { runCatching { mmr.release() } }
        } else {
            runCatching {
                val opts = BitmapFactory.Options().apply { inSampleSize = 4 }
                context.contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, opts) }
            }.getOrNull()
        }
        return bmp?.let { b ->
            try { ByteArrayOutputStream().use { out -> b.compress(Bitmap.CompressFormat.JPEG, 75, out); out.toByteArray() } }
            finally { b.recycle() }
        }
    }

    fun openStatus(context: Context, rawUri: String, mime: String): Boolean = runCatching {
        val intent = Intent(Intent.ACTION_VIEW)
            .setDataAndType(Uri.parse(rawUri), mime.ifBlank { "*/*" })
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION)
        context.startActivity(intent)
        true
    }.getOrDefault(false)

    fun saveStatusLocally(context: Context, rawUri: String, rawName: String): String? = runCatching {
        val safeName = rawName.replace(Regex("[^A-Za-z0-9._-]"), "_").ifBlank { "status_${System.currentTimeMillis()}.jpg" }
        val dir = File(context.filesDir, "nano/saved_statuses").apply { mkdirs() }
        val out = File(dir, safeName)
        context.contentResolver.openInputStream(Uri.parse(rawUri))?.use { input ->
            FileOutputStream(out).use { input.copyTo(it) }
        } ?: return null
        if (out.isFile && out.length() > 0L) out.absolutePath else null
    }.getOrNull()
}
