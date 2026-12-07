package dev.nanoai.mobile.channels

import android.Manifest
import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.webkit.MimeTypeMap
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * Canal nativo `com.nanoai/media_capture` para cámara, apertura segura de multimedia y miniaturas.
 *
 * QUÉ HACE:
 * 1. Captura fotos con la app de cámara del sistema vía `FileProvider`.
 * 2. Abre videos, imágenes o documentos en apps externas usando `content://` (evita `FileUriExposedException`).
 * 3. Extrae un fotograma real de videos locales (`MediaMetadataRetriever`) para mostrar miniatura en Tienda.
 *
 * CÓMO FUNCIONA:
 * Ejecuta la decodificación de fotogramas en un hilo único dedicado y libera todo en `close()`.
 */
class MediaCaptureChannelHandler(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.nanoai/media_capture"
        private const val REQUEST_CAPTURE_PHOTO = 4301
        private const val REQUEST_CAMERA_PERMISSION = 4302
        private const val REQUEST_SCAN_DOCUMENT = 4303
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val thumbExecutor = Executors.newSingleThreadExecutor()
    @Volatile private var closed = false
    private var pendingResult: MethodChannel.Result? = null
    private var pendingFile: File? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingScanResult: MethodChannel.Result? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (closed) {
            result.error("channel_closed", "El canal de medios ya fue cerrado", null)
            return
        }
        when (call.method) {
            "capturePhoto" -> capturePhoto(result)
            "scanDocument" -> scanDocument(result)
            "openMediaFile" -> openMediaFile(call.argument<String>("path").orEmpty(), result)
            "videoThumbnail" -> generateVideoThumbnail(call.argument<String>("path").orEmpty(), result)
            else -> result.notImplemented()
        }
    }

    /** Lanza el escáner documental ML Kit (bordes, perspectiva, filtros y PDF multipágina). */
    private fun scanDocument(result: MethodChannel.Result) {
        if (pendingResult != null || pendingPermissionResult != null || pendingScanResult != null) {
            result.error("capture_busy", "Ya hay una captura o escaneo en curso", null)
            return
        }
        DocumentScannerHelper.launch(
            activity = activity,
            requestCode = REQUEST_SCAN_DOCUMENT,
            onStarted = { pendingScanResult = result },
            onError = { code, msg -> pendingScanResult = null; result.error(code, msg, null) },
        )
    }

    /** Verifica permiso runtime CAMERA antes de abrir la cámara del sistema. */
    private fun capturePhoto(result: MethodChannel.Result) {
        if (pendingResult != null || pendingPermissionResult != null) {
            result.error("capture_busy", "Ya hay una captura en curso", null)
            return
        }
        val granted = Build.VERSION.SDK_INT < 23 || ContextCompat.checkSelfPermission(
            activity,
            Manifest.permission.CAMERA,
        ) == PackageManager.PERMISSION_GRANTED
        if (!granted) {
            pendingPermissionResult = result
            ActivityCompat.requestPermissions(
                activity,
                arrayOf(Manifest.permission.CAMERA),
                REQUEST_CAMERA_PERMISSION,
            )
            return
        }
        launchCameraIntent(result)
    }

    private fun launchCameraIntent(result: MethodChannel.Result) {
        val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE)
        try {
            val directory = File(activity.cacheDir, "nano_capture").apply { mkdirs() }
            val output = File(directory, "photo-${System.currentTimeMillis()}.jpg")
            val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.fileprovider", output)
            intent.putExtra(MediaStore.EXTRA_OUTPUT, uri)
            intent.clipData = ClipData.newRawUri("NanoAI capture", uri)
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
            pendingResult = result
            pendingFile = output
            activity.startActivityForResult(intent, REQUEST_CAPTURE_PHOTO)
        } catch (error: Exception) {
            clearPending(deleteFile = true)
            result.error("camera_launch_failed", error.message, null)
        }
    }

    private fun resolveLocalFile(rawPath: String): File {
        val clean = rawPath.trim()
        if (clean.startsWith("file://")) {
            val decoded = runCatching { android.net.Uri.parse(clean).path }.getOrNull()
            if (!decoded.isNullOrBlank()) return File(decoded)
        }
        return File(clean)
    }

    private fun openMediaFile(rawPath: String, result: MethodChannel.Result) {
        val file = resolveLocalFile(rawPath)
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

    private fun generateVideoThumbnail(rawPath: String, result: MethodChannel.Result) =
        VideoThumbnailHelper.generate(
            cacheDir = activity.cacheDir,
            file = resolveLocalFile(rawPath),
            executor = thumbExecutor,
            mainHandler = mainHandler,
            isClosed = { closed },
            result = result,
        )

    /** Resuelve la solicitud de permiso CAMERA y abre la cámara si fue concedido. */
    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != REQUEST_CAMERA_PERMISSION) return false
        val result = pendingPermissionResult ?: return true
        pendingPermissionResult = null
        val granted = grantResults.isNotEmpty() &&
            grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        if (granted) launchCameraIntent(result)
        else result.error("camera_permission_denied", "Permiso de cámara denegado", null)
        return true
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent? = null): Boolean {
        if (requestCode == REQUEST_SCAN_DOCUMENT) {
            val scanRes = pendingScanResult ?: return true
            pendingScanResult = null
            DocumentScannerHelper.handleResult(activity, resultCode, data, scanRes)
            return true
        }
        if (requestCode != REQUEST_CAPTURE_PHOTO) return false
        val result = pendingResult ?: return true
        val file = pendingFile
        if (resultCode == Activity.RESULT_OK && file?.isFile == true && file.length() > 0L) {
            result.success(mapOf("path" to file.absolutePath, "name" to file.name, "sizeBytes" to file.length()))
            clearPending(deleteFile = false)
        } else {
            result.success(null)
            clearPending(deleteFile = true)
        }
        return true
    }

    /** Cierra el canal de forma idempotente, cancela el executor y evita callbacks tardíos. */
    fun close() {
        closed = true
        pendingPermissionResult?.error("activity_destroyed", "La pantalla se cerró durante la solicitud de cámara", null)
        pendingPermissionResult = null
        pendingScanResult?.error("activity_destroyed", "La pantalla se cerró durante el escaneo", null)
        pendingScanResult = null
        pendingResult?.error("activity_destroyed", "La pantalla se cerró durante la captura", null)
        clearPending(deleteFile = true)
        thumbExecutor.shutdownNow()
    }

    private fun clearPending(deleteFile: Boolean) {
        if (deleteFile) pendingFile?.delete()
        pendingResult = null
        pendingFile = null
    }
}
