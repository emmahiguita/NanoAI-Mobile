package dev.nanoai.mobile.channels

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import com.google.mlkit.vision.documentscanner.GmsDocumentScannerOptions
import com.google.mlkit.vision.documentscanner.GmsDocumentScanning
import com.google.mlkit.vision.documentscanner.GmsDocumentScanningResult
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

/**
 * Escáner documental nativo con ML Kit Document Scanner (`SCANNER_MODE_FULL`).
 *
 * QUÉ HACE: Lanza la cámara documental de Google Play Services con detección
 *   automática de bordes, recorte de perspectiva, limpieza de sombras, filtros
 *   (documento/B&N/color) y captura multi-página en PDF + JPEG.
 * CÓMO FUNCIONA: Obtiene un `IntentSender` de `GmsDocumentScanning`, lo lanza
 *   con `startIntentSenderForResult` y copia los resultados `content://` al
 *   directorio privado `cacheDir/nano_capture` para que `PdfTextExtraction` pueda leerlos.
 * POR QUÉ EXISTE: Aplica SRP para brindar escaneo nivel CamScanner sin mantener
 *   código nativo de visión computacional manual y conservando archivos < 200 líneas.
 */
internal object DocumentScannerHelper {
    fun launch(
        activity: Activity,
        requestCode: Int,
        onStarted: () -> Unit,
        onError: (code: String, message: String) -> Unit,
    ) {
        val options = GmsDocumentScannerOptions.Builder()
            .setScannerMode(GmsDocumentScannerOptions.SCANNER_MODE_FULL)
            .setGalleryImportAllowed(true)
            .setPageLimit(15)
            .setResultFormats(
                GmsDocumentScannerOptions.RESULT_FORMAT_PDF,
                GmsDocumentScannerOptions.RESULT_FORMAT_JPEG,
            )
            .build()

        GmsDocumentScanning.getClient(options)
            .getStartScanIntent(activity)
            .addOnSuccessListener { intentSender ->
                try {
                    onStarted()
                    activity.startIntentSenderForResult(intentSender, requestCode, null, 0, 0, 0)
                } catch (e: Exception) {
                    onError("scanner_launch_failed", e.message ?: "No se pudo abrir el escáner")
                }
            }
            .addOnFailureListener { e ->
                onError(
                    "scanner_unavailable",
                    e.message ?: "Escáner documental no disponible en este dispositivo",
                )
            }
    }

    fun handleResult(
        activity: Activity,
        resultCode: Int,
        data: Intent?,
        result: MethodChannel.Result,
    ) {
        if (resultCode != Activity.RESULT_OK || data == null) {
            result.success(null)
            return
        }
        val scanResult = GmsDocumentScanningResult.fromActivityResultIntent(data)
        if (scanResult == null) {
            result.success(null)
            return
        }
        val captureDir = File(activity.cacheDir, "nano_capture").apply { mkdirs() }
        val stamp = System.currentTimeMillis()
        val pages = scanResult.pages.orEmpty()
        val pagePaths = ArrayList<String>(pages.size)
        pages.forEachIndexed { idx, page ->
            val pageOut = File(captureDir, "scan-$stamp-p${idx + 1}.jpg")
            if (copyUri(activity, page.imageUri, pageOut)) {
                pagePaths.add(pageOut.absolutePath)
            }
        }
        val previewPath = pagePaths.firstOrNull()
        val pdfInfo = scanResult.pdf
        if (pdfInfo != null) {
            val pdfOut = File(captureDir, "scan-$stamp.pdf")
            if (copyUri(activity, pdfInfo.uri, pdfOut)) {
                val payload = mutableMapOf<String, Any>(
                    "path" to pdfOut.absolutePath,
                    "name" to pdfOut.name,
                    "sizeBytes" to pdfOut.length(),
                    "pageCount" to pdfInfo.pageCount,
                    "pagePaths" to pagePaths,
                )
                if (previewPath != null) payload["previewImagePath"] = previewPath
                result.success(payload)
                return
            }
        }
        if (previewPath != null) {
            val imgFile = File(previewPath)
            result.success(
                mapOf(
                    "path" to imgFile.absolutePath,
                    "name" to imgFile.name,
                    "sizeBytes" to imgFile.length(),
                    "pageCount" to pagePaths.size.coerceAtLeast(1),
                    "previewImagePath" to previewPath,
                    "pagePaths" to pagePaths,
                ),
            )
            return
        }
        result.success(null)
    }

    /** Abre un archivo local en apps externas usando FileProvider (`content://`). */
    fun openMediaFile(activity: Activity, file: File, result: MethodChannel.Result) {
        if (!file.exists()) {
            result.success(false)
            return
        }
        try {
            val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.fileprovider", file)
            val ext = file.extension.lowercase()
            val mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext)
                ?: if (ext in setOf("mp4", "mov", "mkv", "webm", "m4v", "3gp")) "video/*" else "*/*"
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, mime)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            activity.startActivity(intent)
            result.success(true)
        } catch (_: Throwable) {
            result.success(false)
        }
    }

    private fun copyUri(activity: Activity, uri: Uri, target: File): Boolean = try {
        activity.contentResolver.openInputStream(uri)?.use { input ->
            FileOutputStream(target).use { output -> input.copyTo(output) }
        }
        target.isFile && target.length() > 0L
    } catch (_: Throwable) {
        target.delete()
        false
    }
}
