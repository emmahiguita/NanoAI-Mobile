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
import dev.nanoai.mobile.notifications.NanoOwnNotificationsPresenter
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * QUÉ HACE: Gestiona el estado y configuración del runtime de automatización en segundo plano
 * y la opción de mostrar siempre las notificaciones propias de Nano en el panel del sistema.
 * CÓMO FUNCIONA: Expone `status`, `setEnabled`, `setAlwaysShowInPanel`, `requestBatteryExemption`
 * y `openAppNotificationSettings` sobre el canal `com.nanoai/automation_background`.
 * POR QUÉ: Permite controlar desde la UI que las notificaciones completas de Nano con su icono
 * se publiquen y muestren siempre en el panel de notificaciones de Android (< 150 líneas).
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
                        "alwaysShowInPanel" to NanoOwnNotificationChannels
                            .isAlwaysShowInPanelEnabled(activity),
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

            "setAlwaysShowInPanel" -> {
                val enabled = call.argument<Boolean>("enabled") != false
                NanoOwnNotificationChannels.setAlwaysShowInPanelEnabled(activity, enabled)
                if (enabled) {
                    NanoOwnNotificationsPresenter.notifyDraftReady(
                        activity,
                        mapOf(
                            "draftId" to "panel_preview_active",
                            "sender" to "Carlos (Cliente WhatsApp)",
                            "originalMessage" to "Hola, ¿tienen disponibilidad para automatizar mi WhatsApp hoy?",
                            "draftText" to "Hola Carlos, sí tenemos disponibilidad hoy. Te comparto el catálogo con IA.",
                        ),
                    )
                }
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
