package dev.nanoai.mobile.channels

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import dev.nanoai.mobile.NanoApplication
import dev.nanoai.mobile.automation.AutomationRuntimeService
import dev.nanoai.mobile.notifications.NanoOwnNotificationChannels
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * QUÉ HACE: Gestiona el estado y configuración del runtime de automatización en segundo plano
 * y expone el estado del interruptor opt-in de borradores IA en notificaciones.
 * CÓMO FUNCIONA: Expone `status`, `setEnabled`, `requestBatteryExemption`
 * y `openAppNotificationSettings` sobre el canal `com.nanoai/automation_background`.
 * POR QUÉ: Permite controlar desde la UI el procesamiento en segundo plano y los permisos
 * reales de notificaciones sin disparar borradores pregrabados de demostración (< 150 líneas).
 */
class AutomationBackgroundChannelHandler(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler {

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> {
                NanoOwnNotificationChannels.ensureChannels(activity)
                val pm = activity.getSystemService(PowerManager::class.java)
                result.success(
                    mapOf(
                        "backgroundEnabled" to isBackgroundEnabled(activity),
                        "draftNotificationsEnabled" to NanoOwnNotificationChannels
                            .isDraftNotificationsEnabled(activity),
                        "listenerGranted" to NotificationManagerCompat
                            .getEnabledListenerPackages(activity)
                            .contains(activity.packageName),
                        "postNotificationsGranted" to NanoOwnNotificationChannels
                            .canPostNotifications(activity),
                        "batteryIgnored" to pm.isIgnoringBatteryOptimizations(
                            activity.packageName,
                        ),
                        "runtimeRunning" to AutomationRuntimeService.running,
                        "pendingCount" to NanoApplication.from(activity)
                            .durableInbox.pendingCount(),
                    ),
                )
            }

            "setEnabled" -> {
                val enabled = call.argument<Boolean>("enabled") == true
                activity.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                    .edit()
                    .putBoolean(KEY_ENABLED, enabled)
                    .apply()
                result.success(true)
            }

            "requestBatteryExemption" -> result.success(requestBatteryExemption())
            "openAppNotificationSettings" -> result.success(openAppNotificationSettings())

            else -> result.notImplemented()
        }
    }

    private fun requestBatteryExemption(): Boolean {
        return try {
            val intent = Intent(
                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                Uri.parse("package:${activity.packageName}"),
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            activity.startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    /**
     * Abre la pantalla oficial de Android para activar/desactivar las notificaciones propias de Nano.
     */
    private fun openAppNotificationSettings(): Boolean {
        return try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
                }
            } else {
                Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.parse("package:${activity.packageName}"),
                )
            }
            activity.startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    companion object {
        const val CHANNEL_NAME = "com.nanoai/automation_background"
        private const val PREFS = "nano_automation"
        private const val KEY_ENABLED = "background_enabled"

        /** Puerta del listener (NLS): procesar en segundo plano activo por defecto. */
        fun isBackgroundEnabled(context: Context): Boolean =
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getBoolean(KEY_ENABLED, true)
    }
}
