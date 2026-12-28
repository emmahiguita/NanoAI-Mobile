package dev.nanoai.mobile.channels

import android.Manifest
import android.app.Activity
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import dev.nanoai.mobile.BuildConfig
import dev.nanoai.mobile.services.AgentAccessibilityService
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * QUÉ HACE: Expone el canal `com.nanoai/device_permissions` para consultar permisos
 * reales de Android, abrir ajustes del sistema, lanzar URLs HTTP(S) y delegar Shizuku.
 *
 * CÓMO FUNCIONA: Enruta cada llamada del [MethodChannel] hacia lecturas de permisos
 * locales, [DeviceSystemStateReader] para estado pasivo de red/hardware o
 * [ShizukuPermissionBridge] para acciones privilegiadas en builds sideload.
 *
 * POR QUÉ EXISTE: Centraliza el contrato nativo de permisos y navegación a ajustes
 * sin acoplar lógica privilegiada de Shizuku ni lecturas de conectividad en una sola clase.
 */
class DevicePermissionsChannelHandler(
    private val activity: Activity,
    private val requestRuntimePermissions: (MethodChannel.Result) -> Unit,
    private val requestWifiAudit: (MethodChannel.Result) -> Unit,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.nanoai/device_permissions"
    }

    private val shizukuBridge = ShizukuPermissionBridge(activity)
    private val shizukuNetwork = ShizukuNetworkBridge(activity)

    /** Libera los puentes de Shizuku y rechaza resultados pendientes al destruir la Activity. */
    fun close() {
        shizukuBridge.close()
        shizukuNetwork.close()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> result.success(status())
            "queryShizukuStatus" -> result.success(shizukuBridge.queryStatus())
            "shizukuQueryPackage" -> result.success(
                shizukuBridge.queryPackage(call.argument<String>("packageName")),
            )
            "shizukuRequestPermission" -> shizukuBridge.requestPermission(result)
            "shizukuForceStop" -> shizukuBridge.forceStop(
                call.argument<String>("packageName"),
                result,
            )
            "shizukuInstall" -> shizukuBridge.install(call.argument<String>("apkPath"), result)
            "shizukuGrantPermission" -> shizukuBridge.grantPermission(
                call.argument<String>("packageName"),
                call.argument<String>("permission"),
                result,
            )
            "systemState" -> result.success(
                DeviceSystemStateReader.read(activity.applicationContext),
            )
            "lanNeighbors" -> shizukuNetwork.neighbors(result)
            "wifiScanResults" -> shizukuNetwork.wifiScanResults(result)
            "packageUids" -> shizukuNetwork.packageUids(result)
            "networkStats" -> shizukuNetwork.networkStats(
                call.argument<Int>("uid") ?: -1,
                result,
            )
            "openUrl" -> result.success(
                openUrl(
                    call.argument<String>("url"),
                    call.argument<String>("packageName"),
                ),
            )
            "requestRuntime" -> requestRuntimePermissions(result)
            "requestWifiAudit" -> requestWifiAudit(result)
            "openAccessibility" -> result.success(
                open(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)),
            )
            "openNotificationAccess" -> result.success(
                open(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)),
            )
            "openAllFilesAccess" -> result.success(openAllFilesAccess())
            "openAppDetails" -> result.success(
                open(
                    Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.parse("package:${activity.packageName}"),
                    ),
                ),
            )
            else -> result.notImplemented()
        }
    }

    /** Devuelve el estado actual de los permisos requeridos por NanoAI en Android. */
    private fun status(): Map<String, Boolean> = mapOf(
        "microphone" to granted(Manifest.permission.RECORD_AUDIO),
        "media" to mediaGranted(),
        "accessibility" to accessibilityGranted(),
        "notificationAccess" to NotificationManagerCompat
            .getEnabledListenerPackages(activity)
            .contains(activity.packageName),
        "allFiles" to (
            if (BuildConfig.PLAY_STORE_BUILD) {
                false
            } else {
                Build.VERSION.SDK_INT < Build.VERSION_CODES.R ||
                    Environment.isExternalStorageManager()
            }
        ),
    )

    /**
     * Abre una URL externa únicamente con esquema `http://` o `https://`.
     * Bloquea `intent://`, `file://` y `content://` para prevenir inyección de intents.
     */
    private fun openUrl(url: String?, targetPackage: String? = null): Boolean {
        val normalized = url?.trim().orEmpty()
        if (normalized.isEmpty()) return false
        if (!(normalized.startsWith("https://") || normalized.startsWith("http://"))) return false
        return try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(normalized))
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            val pkg = targetPackage?.trim().orEmpty()
            if (pkg.isNotEmpty()) {
                intent.setPackage(pkg)
            }
            try {
                activity.startActivity(intent)
                true
            } catch (_: Throwable) {
                if (pkg.isNotEmpty()) {
                    intent.setPackage(null)
                    activity.startActivity(intent)
                    true
                } else {
                    false
                }
            }
        } catch (_: Throwable) {
            false
        }
    }

    private fun mediaGranted(): Boolean {
        val permissions = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            arrayOf(
                Manifest.permission.READ_MEDIA_IMAGES,
                Manifest.permission.READ_MEDIA_VIDEO,
                Manifest.permission.READ_MEDIA_AUDIO,
            )
        } else {
            arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE)
        }
        return permissions.all(::granted)
    }

    private fun granted(permission: String): Boolean =
        activity.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun accessibilityGranted(): Boolean {
        val expected = ComponentName(activity, AgentAccessibilityService::class.java)
        val enabled = Settings.Secure.getString(
            activity.contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES,
        ) ?: return false
        return enabled.split(':').any { flattened ->
            ComponentName.unflattenFromString(flattened) == expected
        }
    }

    private fun openAllFilesAccess(): Boolean {
        if (BuildConfig.PLAY_STORE_BUILD) return false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return true
        return open(
            Intent(
                Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                Uri.parse("package:${activity.packageName}"),
            ),
        )
    }

    private fun open(intent: Intent): Boolean = try {
        activity.startActivity(intent)
        true
    } catch (_: Exception) {
        false
    }
}
