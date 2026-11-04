package dev.nanoai.mobile.notifications

import android.app.KeyguardManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.RemoteInput
import dev.nanoai.mobile.R
import dev.nanoai.mobile.channels.AutomationConfirmationActionReceiver
import dev.nanoai.mobile.channels.NotificationAutomationChannelHandler
import dev.nanoai.mobile.services.NanoOwlNotificationBadge
import dev.nanoai.mobile.services.NotificationAutomationBridge
import java.util.UUID

/**
 * QUÉ HACE: Presenta la notificación de confirmación de gobernanza (con botones
 * Confirmar, Cancelar y Revisar) y procesa las acciones de notificación propia.
 * CÓMO FUNCIONA: Valida que el dispositivo esté desbloqueado antes de confirmar o
 * despachar un borrador, y verifica el contextFingerprint en NotificationAutomationService.
 * POR QUÉ: Garantiza que tanto el Dashboard como el Búho puedan confirmar o cancelar
 * acciones pausadas y enviar borradores sin saltarse las guardas de seguridad.
 */
object NanoGovernanceConfirmationPresenter {
    fun show(context: Context): Boolean {
        if (!NanoOwnNotificationChannels.canPostNotifications(context)) return false
        NanoOwnNotificationChannels.ensureChannels(context)

        val id = NanoOwnNotificationChannels.CONFIRMATION_NOTIFICATION_ID
        val reviewPending = NanoOwnNotificationChannels.buildRoutePendingIntent(
            context = context,
            requestCode = id,
            route = "/automation",
        )
        val confirmPending = PendingIntent.getBroadcast(
            context,
            id + 1,
            Intent(context, AutomationConfirmationActionReceiver::class.java)
                .setAction(NanoOwnNotificationChannels.ACTION_CONFIRM_AUTOMATION),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val cancelPending = PendingIntent.getBroadcast(
            context,
            id + 2,
            Intent(context, AutomationConfirmationActionReceiver::class.java)
                .setAction(NanoOwnNotificationChannels.ACTION_CANCEL_AUTOMATION),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = NotificationCompat.Builder(
            context,
            NanoOwnNotificationChannels.CONFIRMATION_CHANNEL_ID,
        )
            .setSmallIcon(R.drawable.ic_nano_confirmation)
            .setContentTitle("Nano necesita confirmación")
            .setContentText("Autoriza o descarta la acción pendiente.")
            .setStyle(
                NotificationCompat.BigTextStyle().bigText(
                    "La automatización está pausada esperando tu autorización. " +
                        "Puedes confirmar, cancelar o revisar el paso en Nano.",
                ),
            )
            .setContentIntent(reviewPending)
            .addAction(R.drawable.ic_nano_confirmation, "Confirmar acción", confirmPending)
            .addAction(0, "Cancelar", cancelPending)
            .addAction(0, "Revisar en Nano", reviewPending)
            .setAutoCancel(true)
            .setCategory(NotificationCompat.CATEGORY_STATUS)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .build()

        return try {
            NotificationManagerCompat.from(context).notify(id, notification)
            NanoOwlNotificationBadge.notifyPending("/automation")
            true
        } catch (_: SecurityException) {
            false
        }
    }
}

/**
 * Procesador de acciones locales (confirmar, cancelar, aprobar/editar borrador).
 */
object NanoNotificationActionHandler {
    fun handle(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        val keyguard = context.getSystemService(KeyguardManager::class.java)

        when (action) {
            NanoOwnNotificationChannels.ACTION_CONFIRM_AUTOMATION -> {
                if (keyguard?.isDeviceLocked == true) return
                if (NotificationAutomationChannelHandler.emitConfirmationAction("confirm")) {
                    NotificationAutomationChannelHandler.dismissConfirmation(context)
                    NanoOwlNotificationBadge.clear()
                }
            }

            NanoOwnNotificationChannels.ACTION_CANCEL_AUTOMATION -> {
                if (NotificationAutomationChannelHandler.emitConfirmationAction("cancel")) {
                    NotificationAutomationChannelHandler.dismissConfirmation(context)
                    NanoOwlNotificationBadge.clear()
                }
            }

            NanoOwnNotificationChannels.ACTION_SEND_DRAFT -> {
                if (keyguard?.isDeviceLocked == true) return
                handleSendDraft(context, intent)
            }

            "dev.nanoai.mobile.action.TEST_DRAFT" -> {
                NanoDraftNotificationPresenter.notifyDraftReady(
                    context,
                    NanoOwnNotificationsPresenter.nanoPerson(context),
                    mapOf(
                        "draftId" to "draft_${System.currentTimeMillis()}",
                        "sender" to (intent.getStringExtra("sender") ?: "Carlos (Cliente WhatsApp)"),
                        "originalMessage" to (intent.getStringExtra("original") ?: "Hola, ¿tienen disponibilidad para automatizar mi WhatsApp hoy?"),
                        "draftText" to (intent.getStringExtra("draft") ?: "Hola Carlos, sí tenemos disponibilidad hoy. Te comparto el catálogo con IA."),
                        "notificationKey" to "test_key",
                        "contextFingerprint" to "test_fp",
                    ),
                )
            }

            "dev.nanoai.mobile.action.TEST_PROMO" -> {
                NanoPromoNotificationPresenter.show(
                    context,
                    mapOf(
                        "promoId" to "promo_${System.currentTimeMillis()}",
                        "title" to (intent.getStringExtra("title") ?: "Nano Negocio • IA"),
                        "benefit" to (intent.getStringExtra("benefit") ?: "Nuevo paquete: Automatización + WhatsApp"),
                        "details" to (intent.getStringExtra("details") ?: "Automatiza respuestas inteligentes 24/7 con tu catálogo."),
                        "actionLabel" to "Ver oferta",
                        "route" to "/promotions",
                    ),
                )
            }
        }
    }

    private fun handleSendDraft(context: Context, intent: Intent) {
        val notifId = intent.getIntExtra("notificationId", 0)
        val notificationKey = intent.getStringExtra("notificationKey").orEmpty()
        val defaultDraft = intent.getStringExtra("draftText").orEmpty()
        val inlineText = RemoteInput.getResultsFromIntent(intent)
            ?.getCharSequence(NanoOwnNotificationChannels.KEY_INLINE_REPLY_TEXT)
            ?.toString()
            ?.trim()
            .orEmpty()
        val finalText = inlineText.ifEmpty { defaultDraft }.trim()
        if (notificationKey.isBlank() || finalText.isBlank()) return

        val service = NotificationAutomationBridge.service ?: return
        val reply = service.reply(
            key = notificationKey,
            text = finalText,
            expectedActionIndex = intent.getIntExtra("actionIndex", -1),
            expectedRemoteInputKey = intent.getStringExtra("remoteInputKey").orEmpty(),
            expectedContextFingerprint = intent.getStringExtra("contextFingerprint").orEmpty(),
            expectedPostTime = intent.getLongExtra("postTime", 0L),
            attemptNonce = UUID.randomUUID().toString(),
        )
        if (reply.ok) {
            if (notifId != 0) {
                NotificationManagerCompat.from(context).cancel(notifId)
            }
            NanoOwlNotificationBadge.clear()
        }
    }
}
