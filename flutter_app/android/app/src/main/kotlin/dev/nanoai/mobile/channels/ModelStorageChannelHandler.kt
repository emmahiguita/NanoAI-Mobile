package dev.nanoai.mobile.channels

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.ParcelFileDescriptor
import android.provider.Settings
import android.util.Log
import dev.nanoai.mobile.MainActivity
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch

/**
 * QUÉ HACE: Expone el canal `com.nanoai/model_storage` para seleccionar carpetas SAF,
 * solicitar acceso completo a almacenamiento, escanear modelos y transferir file
 * descriptors al worker `:nanoshell`.
 *
 * CÓMO FUNCIONA: Coordina el ciclo de vida de permisos de [MainActivity] (`onResume` y
 * `onActivityResult`) y delega los recorridos bloqueantes a [ModelStorageFileScanner]
 * y [ModelStorageSafScanner] dentro de [ioScope], respondiendo siempre en [mainHandler].
 *
 * POR QUÉ EXISTE: Permite leer modelos locales grandes (GGUF/safetensors/ONNX) sin
 * duplicarlos en el sandbox interno de la app, manteniendo este handler ligero (`< 200` líneas).
 */
class ModelStorageChannelHandler(
    private val activity: MainActivity,
    private val ioScope: CoroutineScope,
    private val mainHandler: Handler,
    private val openFdInWorker: (String, ParcelFileDescriptor) -> String?,
) : MethodChannel.MethodCallHandler {

    companion object {
        private const val TAG = "ModelStorage"
        const val CHANNEL_NAME = "com.nanoai/model_storage"
        const val REQUEST_PICK_TREE = 0xA12E
        private const val PREFS_NAME = "nanoai_model_storage"
        private const val KEY_TREE_URI = "tree_uri"
    }

    private val prefs by lazy {
        activity.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    }

    private var pendingPick: MethodChannel.Result? = null
    private var pendingAllFiles: MethodChannel.Result? = null

    /** Libera resultados pendientes de selectores SAF o paneles de ajustes si la Activity muere. */
    fun close() {
        pendingPick?.error("activity_destroyed", "Activity destruida durante pickTree", null)
        pendingPick = null
        pendingAllFiles?.error("activity_destroyed", "Activity destruida durante requestAllFilesAccess", null)
        pendingAllFiles = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pickTree" -> handlePickTree(result)
            "persistedTree" -> result.success(persistedTreeUri())
            "scan" -> handleScan(result)
            "openFd" -> handleOpenFd(call, result)
            "scanAll" -> handleScanAll(result)
            "hasAllFilesAccess" -> result.success(hasAllFilesAccess())
            "requestAllFilesAccess" -> handleRequestAllFilesAccess(result)
            else -> result.notImplemented()
        }
    }

    /** Resuelve `requestAllFilesAccess` con el estado real al volver de Ajustes. */
    fun onResume() {
        val pending = pendingAllFiles ?: return
        pendingAllFiles = null
        pending.success(hasAllFilesAccess())
    }

    /** Reenvío de [MainActivity.onActivityResult] para resolver `pickTree`. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != REQUEST_PICK_TREE) return
        val pending = pendingPick ?: return
        pendingPick = null

        val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
        if (uri == null) {
            pending.success(null)
            return
        }
        try {
            activity.contentResolver.takePersistableUriPermission(
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION,
            )
            prefs.edit().putString(KEY_TREE_URI, uri.toString()).apply()
        } catch (e: Exception) {
            Log.w(TAG, "takePersistableUriPermission falló: ${e.message}")
        }
        pending.success(uri.toString())
    }

    private fun hasAllFilesAccess(): Boolean =
        Build.VERSION.SDK_INT < 30 || Environment.isExternalStorageManager()

    private fun handleRequestAllFilesAccess(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 30 || hasAllFilesAccess()) {
            result.success(true)
            return
        }
        pendingAllFiles?.error("pending", "solicitud anterior aún abierta", null)
        pendingAllFiles = result
        try {
            activity.startActivity(
                Intent(
                    Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                    Uri.parse("package:${activity.packageName}"),
                ),
            )
        } catch (e: Exception) {
            pendingAllFiles = null
            result.error("launch_failed", e.message, null)
        }
    }

    private fun handleScanAll(result: MethodChannel.Result) {
        if (!hasAllFilesAccess()) {
            result.success(null)
            return
        }
        ioScope.launch {
            val found = ModelStorageFileScanner.walkAllReadableRoots(activity.applicationContext)
            mainHandler.post { result.success(found) }
        }
    }

    private fun handlePickTree(result: MethodChannel.Result) {
        pendingPick?.error("pick_pending", "solicitud anterior aún abierta", null)
        pendingPick = result
        try {
            activity.startActivityForResult(
                Intent(Intent.ACTION_OPEN_DOCUMENT_TREE),
                REQUEST_PICK_TREE,
            )
        } catch (e: Exception) {
            pendingPick = null
            result.error("launch_failed", e.message, null)
        }
    }

    private fun persistedTreeUri(): String? = prefs.getString(KEY_TREE_URI, null)

    private fun handleScan(result: MethodChannel.Result) {
        val treeStr = persistedTreeUri()
        if (treeStr == null) {
            result.success(null)
            return
        }
        ioScope.launch {
            val found = ModelStorageSafScanner.walkTree(activity.contentResolver, Uri.parse(treeStr))
            mainHandler.post { result.success(found) }
        }
    }

    /** Abre un documento SAF en solo lectura y transfiere el descriptor al worker. */
    private fun handleOpenFd(call: MethodCall, result: MethodChannel.Result) {
        val uriStr = call.argument<String>("uri") ?: run {
            result.error("bad_args", "falta uri", null)
            return
        }
        ioScope.launch {
            val pfd = try {
                activity.contentResolver.openFileDescriptor(Uri.parse(uriStr), "r")
            } catch (e: Exception) {
                Log.w(TAG, "openFileDescriptor falló: ${e.message}")
                null
            }
            if (pfd == null) {
                mainHandler.post { result.error("open_failed", "no se pudo abrir $uriStr", null) }
                return@launch
            }
            val fdPath = try {
                openFdInWorker(uriStr, pfd)
            } catch (e: Exception) {
                Log.w(TAG, "openFdInWorker falló: ${e.message}")
                null
            } finally {
                try {
                    pfd.close()
                } catch (_: Exception) {
                    // Cierre best-effort del descriptor local ya transferido.
                }
            }
            mainHandler.post {
                if (fdPath != null) result.success(fdPath)
                else result.error("worker_fd_failed", "worker rechazó el fd", null)
            }
        }
    }
}
