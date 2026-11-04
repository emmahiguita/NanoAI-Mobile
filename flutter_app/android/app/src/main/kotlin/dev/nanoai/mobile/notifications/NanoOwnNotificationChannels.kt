package dev.nanoai.mobile.notifications

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import dev.nanoai.mobile.MainActivity

/**
 * QUÉ HACE: Centraliza los canales de alta prioridad (v2), identificadores, permisos,
 * preferencias de visibilidad permanente en el panel y PendingIntents de Nano Mobile.
 * CÓMO FUNCIONA: Registra canales con IMPORTANCE_HIGH y VISIBILITY_PUBLIC limpiando IDs
 * antiguos degradados por el sistema, y persiste `always_show_nano_notifications` (activo por defecto).
 * POR QUÉ: Garantiza que las notificaciones propias de Nano aparezcan siempre completas con banner
 * e icono oficial en el panel de notificaciones de Android.
 */
object NanoOwnNotificationChannels {
    const val CONFIRMATION_CHANNEL_ID = "nano_automation_confirmation_v2"
    const val NOTICE_CHANNEL_ID = "nano_rule_notices_v2"
    const val DRAFT_CHANNEL_ID = "nano_draft_notices_v2"
    const val SCHEDULED_CHANNEL_ID = "nano_scheduled_messages_v2"
    const val PROMO_CHANNEL_ID = "nano_promotions_v2"

    private const val PREFS_NAME = "nano_automation"
    private const val KEY_ALWAYS_SHOW_IN_PANEL = "always_show_nano_notifications"

    const val NOTICES_GROUP_KEY = "dev.nanoai.NOTICES_GROUP"
    const val CONFIRMATION_NOTIFICATION_ID = 0x4E41
    const val NOTICE_SUMMARY_ID = 0x4E42

    const val ACTION_CONFIRM_AUTOMATION = "dev.nanoai.mobile.action.CONFIRM_AUTOMATION"
    const val ACTION_CANCEL_AUTOMATION = "dev.nanoai.mobile.action.CANCEL_AUTOMATION"
    const val ACTION_SEND_DRAFT = "dev.nanoai.mobile.action.SEND_DRAFT"
    const val KEY_INLINE_REPLY_TEXT = "nano_inline_reply_text"

    /**
     * Indica si las notificaciones completas de Nano deben mostrarse siempre en el panel
     * de notificaciones al recibir mensajes entrantes (activo por defecto).
     */
    fun isAlwaysShowInPanelEnabled(context: Context): Boolean =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getBoolean(KEY_ALWAYS_SHOW_IN_PANEL, true)

    /**
     * Actualiza la preferencia para mostrar siempre las notificaciones de Nano en el panel.
     */
    fun setAlwaysShowInPanelEnabled(context: Context, enabled: Boolean) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_ALWAYS_SHOW_IN_PANEL, enabled)
            .apply()
    }

    /**
     * Comprueba si Nano tiene permiso real del sistema para publicar notificaciones propias.
     */
    fun canPostNotifications(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) return false
        }
        return NotificationManagerCompat.from(context).areNotificationsEnabled()
    }

    /**
     * Registra de forma idempotente los canales propios de Nano en Android 8.0+ con IMPORTANCE_HIGH.
     */
    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        listOf(
            "nano_automation_confirmation", "nano_rule_notices",
            "nano_draft_notices", "nano_scheduled_messages", "nano_promotions",
        ).forEach { runCatching { manager.deleteNotificationChannel(it) } }

        val channels = listOf(
            NotificationChannel(
                NOTICE_CHANNEL_ID,
                "Avisos y recordatorios de Nano",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Alertas de reglas, recordatorios por hora y eventos del asistente"
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                enableVibration(true)
                setShowBadge(true)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) setAllowBubbles(true)
            },
            NotificationChannel(
                DRAFT_CHANNEL_ID,
                "Respuestas y Mensajes de Nano AI",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Notificaciones completas de Nano con borradores IA, respuesta directa y adjuntos"
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                enableVibration(true)
                setShowBadge(true)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) setAllowBubbles(true)
            },
            NotificationChannel(
                CONFIRMATION_CHANNEL_ID,
                "Confirmaciones de automatización",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Solicitudes de autorización antes de acciones sensibles"
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                enableVibration(true)
                setShowBadge(true)
            },
            NotificationChannel(
                SCHEDULED_CHANNEL_ID,
                "Mensajes programados",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Estado de envíos programados por alarma"
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                enableVibration(true)
                setShowBadge(true)
            },
            NotificationChannel(
                PROMO_CHANNEL_ID,
                "Promociones y Novedades de Nano",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Novedades, ofertas de servicios y avisos comerciales de Nano Negocio"
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                enableVibration(true)
                setShowBadge(true)
            },
        )
        channels.forEach(manager::createNotificationChannel)
    }

    /**
     * QUÉ HACE: Construye un PendingIntent seguro para enrutar hacia pantallas específicas de Nano.
     * CÓMO FUNCIONA: Codifica los extras como query parameters en la ruta destino si existen.
     * POR QUÉ: Permite navegación directa y profunda (ej: deep-link para adjuntar en chat específico).
     */
    private fun appendQuery(route: String, extras: Map<String, String>): String {
        if (extras.isEmpty()) return route
        val q = extras.entries.joinToString("&") { (k, v) ->
            "${java.net.URLEncoder.encode(k, "UTF-8")}=${java.net.URLEncoder.encode(v, "UTF-8")}"
        }
        return if (route.contains("?")) "$route&$q" else "$route?$q"
    }

    fun buildRoutePendingIntent(
        context: Context,
        requestCode: Int,
        route: String,
        extras: Map<String, String> = emptyMap(),
        isMutable: Boolean = false,
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            putExtra("route", appendQuery(route, extras))
            extras.forEach { (k, v) -> putExtra(k, v) }
        }
        val flags = if (isMutable && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getActivity(context, requestCode, intent, flags)
    }

    /** Construye un PendingIntent hacia NanoBubbleActivity para burbujas nativas de Android 11+. */
    fun buildBubblePendingIntent(
        context: Context,
        requestCode: Int,
        route: String = "/automation/messages",
        extras: Map<String, String> = emptyMap(),
    ): PendingIntent {
        val intent = Intent(context, dev.nanoai.mobile.NanoBubbleActivity::class.java).apply {
            action = Intent.ACTION_VIEW
            putExtra("route", appendQuery(route, extras))
            extras.forEach { (k, v) -> putExtra(k, v) }
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getActivity(context, requestCode, intent, flags)
    }
}
