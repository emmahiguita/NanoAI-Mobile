package dev.nanoai.mobile.services.whatsapp

import android.util.Log
import dev.nanoai.mobile.services.NotificationAutomationBridge

/**
 * QUÉ HACE: Intenta enviar texto a un contacto de WhatsApp en segundo plano (0 ms, sin abrir
 *           la actividad de WhatsApp) reutilizando el RemoteInput de una notificación activa
 *           de conversación directa en [NotificationAutomationBridge].
 * CÓMO FUNCIONA: Inspecciona el snapshot actual de notificaciones activas del paquete objetivo,
 *                descarta chats grupales (`isGroup == true`) y verifica que exista exactamente
 *                una notificación directa con `canReply == true` cuya identidad coincida con el
 *                JID, teléfono o nombre exacto del destinatario resuelto en `ContactsContract`.
 * POR QUÉ: Permite despachar mensajes instantáneamente sin cambiar de app cuando Android mantiene
 *          vivo el canal `RemoteInput` de ese contacto, degradando de forma transparente al
 *          encadenamiento rápido (`Fast-Chain`) si no existe notificación activa.
 */
internal object WhatsAppSilentNotificationSender {
    private const val TAG = "nanoagent_silent"

    /**
     * Intenta enviar [text] a [link] sin abrir WhatsApp.
     *
     * @param link Vínculo verificado de WhatsApp (`jid`, `phoneDigits`, `displayName`).
     * @param text Texto autorizado a enviar.
     * @param pkg Paquete de WhatsApp objetivo (`com.whatsapp` o `com.whatsapp.w4b`).
     * @return `true` si el `PendingIntent` de `RemoteInput` fue despachado con éxito; `false` si
     *         debe continuar por apertura rápida de chat.
     */
    fun trySend(link: WhatsAppContactLink, text: String, pkg: String): Boolean {
        val service = NotificationAutomationBridge.service ?: return false
        val targetName = WhatsAppPickerInteractionHelper.normalizeIdentity(link.displayName)
        val targetDigits = link.phoneDigits.filter(Char::isDigit)
        val targetJid = link.jid.lowercase()

        val candidates = service.snapshot(limit = 60).filter { row ->
            val rowPkg = (row["package"] as? String).orEmpty()
            val isGroup = (row["isGroup"] as? Boolean) ?: false
            val canReply = (row["canReply"] as? Boolean) ?: false
            if (!rowPkg.equals(pkg, ignoreCase = true) || isGroup || !canReply) return@filter false

            val shortcutId = (row["shortcutId"] as? String).orEmpty().lowercase()
            val convId = (row["conversationId"] as? String).orEmpty().lowercase()
            val senderKey = (row["senderKey"] as? String).orEmpty().lowercase()
            val key = (row["key"] as? String).orEmpty().lowercase()
            val jidMatched = targetJid.isNotBlank() && (
                shortcutId.contains(targetJid) ||
                    convId.contains(targetJid) ||
                    senderKey.contains(targetJid) ||
                    key.contains(targetJid)
                )
            val digitsMatched = targetDigits.length >= 7 && (
                shortcutId.contains(targetDigits) ||
                    convId.contains(targetDigits) ||
                    senderKey.contains(targetDigits) ||
                    key.contains(targetDigits)
                )
            val senderNorm = WhatsAppPickerInteractionHelper.normalizeIdentity((row["sender"] as? String).orEmpty())
            val titleNorm = WhatsAppPickerInteractionHelper.normalizeIdentity((row["title"] as? String).orEmpty())
            val exactNameMatched = targetName.isNotEmpty() && (senderNorm == targetName || titleNorm == targetName)

            jidMatched || digitsMatched || exactNameMatched
        }

        if (candidates.size != 1) return false
        val match = candidates.single()
        val notifKey = (match["key"] as? String).orEmpty()
        if (notifKey.isBlank()) return false

        val reply = service.reply(
            key = notifKey,
            text = text,
            expectedActionIndex = (match["actionIndex"] as? Number)?.toInt() ?: -1,
            expectedRemoteInputKey = (match["remoteInputKey"] as? String).orEmpty(),
            expectedPostTime = (match["postTime"] as? Number)?.toLong() ?: 0L,
        )
        if (reply.ok) {
            Log.i(TAG, "Envío silencioso 0ms por RemoteInput completado para ${link.displayName} (${link.jid})")
        } else {
            Log.d(TAG, "RemoteInput no disponible para ${link.displayName} (${reply.code}); usando Fast-Chain")
        }
        return reply.ok
    }
}
