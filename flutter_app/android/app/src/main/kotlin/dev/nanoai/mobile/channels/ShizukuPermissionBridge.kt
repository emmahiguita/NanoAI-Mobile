package dev.nanoai.mobile.channels

import android.app.Activity
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import dev.nanoai.mobile.BuildConfig
import io.flutter.plugin.common.MethodChannel
import rikka.shizuku.Shizuku

/**
 * QUÉ HACE: Gestiona el estado, solicitud de permiso y validación de parámetros para
 * las operaciones tipadas de Shizuku (`queryStatus`, `requestPermission`, `queryPackage`,
 * `forceStop`, `install` y `grantPermission`).
 *
 * CÓMO FUNCIONA: Bloquea Shizuku en builds de Play Store, valida nombres de paquete
 * Android con expresión regular estricta y delega el enlace Binder a [ShizukuUserServiceRunner].
 *
 * POR QUÉ EXISTE: Aísla la política de autorización de Shizuku fuera de
 * [DevicePermissionsChannelHandler] con responsabilidades acotadas (`< 200` líneas).
 */
internal class ShizukuPermissionBridge(
    private val activity: Activity,
) {
    private companion object {
        const val REQ_SHIZUKU_PERMISSION = 1001
        val VALID_PACKAGE_REGEX = Regex("[a-zA-Z][a-zA-Z0-9._]*")
    }

    private var pendingPermissionResult: MethodChannel.Result? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val userServiceRunner = ShizukuUserServiceRunner(activity, mainHandler)

    private val permissionListener =
        Shizuku.OnRequestPermissionResultListener { requestCode, grantResult ->
            if (requestCode == REQ_SHIZUKU_PERMISSION) {
                mainHandler.post {
                    pendingPermissionResult?.success(
                        grantResult == PackageManager.PERMISSION_GRANTED,
                    )
                    pendingPermissionResult = null
                }
            }
        }

    init {
        if (!BuildConfig.PLAY_STORE_BUILD) {
            try {
                Shizuku.removeRequestPermissionResultListener(permissionListener)
                Shizuku.addRequestPermissionResultListener(permissionListener)
            } catch (_: Throwable) {
                // Shizuku no disponible o no soportado en el dispositivo actual.
            }
        }
    }

    /** Desregistra el listener estático de Shizuku y evita retener la referencia de Activity. */
    fun close() {
        if (!BuildConfig.PLAY_STORE_BUILD) {
            try {
                Shizuku.removeRequestPermissionResultListener(permissionListener)
            } catch (_: Throwable) {
                // Ignora si el binder ya se desconectó.
            }
        }
        pendingPermissionResult?.error("activity_destroyed", "Activity destruida antes de responder Shizuku", null)
        pendingPermissionResult = null
        userServiceRunner.close()
    }

    /** Consulta pasivamente instalación, binder activo y permiso concedido en Shizuku. */
    fun queryStatus(): Map<String, Any?> {
        if (BuildConfig.PLAY_STORE_BUILD) {
            return mapOf("installed" to false, "binderAlive" to false, "permissionGranted" to false)
        }
        val installed = isShizukuAppInstalled()
        val binderAlive = try { Shizuku.pingBinder() } catch (_: Throwable) { false }
        val permissionGranted = if (binderAlive) {
            try { Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED }
            catch (_: Throwable) { false }
        } else {
            false
        }
        return mapOf(
            "installed" to installed,
            "binderAlive" to binderAlive,
            "permissionGranted" to permissionGranted,
        )
    }

    /** Solicita autorización explícita al usuario mediante el diálogo oficial de Shizuku. */
    fun requestPermission(result: MethodChannel.Result) {
        if (rejectIfPlayStore(result)) return
        val granted = try {
            Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED
        } catch (_: Throwable) {
            false
        }
        if (granted) {
            result.success(true)
            return
        }
        if (pendingPermissionResult != null) {
            result.error("permission_pending", "solicitud Shizuku ya abierta", null)
            return
        }
        pendingPermissionResult = result
        try {
            Shizuku.requestPermission(REQ_SHIZUKU_PERMISSION)
        } catch (e: Throwable) {
            pendingPermissionResult = null
            result.error("shizuku_unsupported", e.message ?: "no soportado", null)
        }
    }

    /** Consulta metadatos de un paquete Android validado confirmando UID real de Shizuku. */
    fun queryPackage(packageName: String?): Map<String, Any?> {
        if (BuildConfig.PLAY_STORE_BUILD) {
            return mapOf("ok" to false, "code" to "SHIZUKU_DISABLED_PLAY_STORE")
        }
        val pkg = packageName?.trim().orEmpty()
        if (!isValidPackage(pkg)) return mapOf("ok" to false, "code" to "INVALID_PACKAGE")
        val shizukuUid = try { Shizuku.getUid() } catch (_: Throwable) { -1 }
        return try {
            val info = activity.packageManager.getPackageInfo(pkg, 0)
            val app = info.applicationInfo
            mapOf(
                "ok" to true,
                "code" to "SHIZUKU_OK",
                "shizukuUid" to shizukuUid,
                "output" to buildString {
                    append("package: ").append(info.packageName).append('\n')
                    append("versionCode: ").append(info.versionCode).append('\n')
                    append("versionName: ").append(info.versionName ?: "unknown").append('\n')
                    append("uid: ").append(app?.uid ?: "unknown").append('\n')
                    append("flags: ").append(app?.flags ?: 0)
                },
            )
        } catch (_: Exception) {
            mapOf("ok" to false, "code" to "PACKAGE_NOT_FOUND")
        }
    }

    /** Detiene de forma controlada un paquete validado usando [ShizukuUserServiceRunner]. */
    fun forceStop(packageName: String?, result: MethodChannel.Result) {
        if (rejectIfPlayStore(result)) return
        val pkg = packageName?.trim().orEmpty()
        if (!isValidPackage(pkg)) {
            result.success(false)
            return
        }
        userServiceRunner.run(result) { it.forceStop(pkg) }
    }

    /** Instala un APK local mediante el UserService tipado de Shizuku. */
    fun install(apkPath: String?, result: MethodChannel.Result) {
        if (rejectIfPlayStore(result)) return
        val path = apkPath?.trim().orEmpty()
        if (path.isEmpty()) {
            result.success(false)
            return
        }
        userServiceRunner.run(result) { it.installPackage(path) }
    }

    /** Concede un permiso runtime a un paquete validado mediante Shizuku. */
    fun grantPermission(packageName: String?, permission: String?, result: MethodChannel.Result) {
        if (rejectIfPlayStore(result)) return
        val pkg = packageName?.trim().orEmpty()
        val perm = permission?.trim().orEmpty()
        if (!isValidPackage(pkg) || perm.isEmpty()) {
            result.success(false)
            return
        }
        userServiceRunner.run(result) { it.grantPermission(pkg, perm) }
    }

    private fun rejectIfPlayStore(result: MethodChannel.Result): Boolean {
        if (!BuildConfig.PLAY_STORE_BUILD) return false
        result.error("SHIZUKU_DISABLED", "Shizuku is disabled in Play Store builds", null)
        return true
    }

    private fun isValidPackage(pkg: String): Boolean =
        pkg.isNotEmpty() && pkg.length <= 255 && VALID_PACKAGE_REGEX.matches(pkg)

    private fun isShizukuAppInstalled(): Boolean {
        val pm = activity.packageManager
        return listOf("moe.shizuku.privileged.api", "moe.shizuku.manager").any { pkg ->
            try { pm.getPackageInfo(pkg, 0); true } catch (_: Exception) { false }
        }
    }
}
