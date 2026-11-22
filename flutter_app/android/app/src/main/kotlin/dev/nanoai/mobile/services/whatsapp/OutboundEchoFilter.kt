package dev.nanoai.mobile.services.whatsapp

import android.app.Notification
import android.os.SystemClock
import android.service.notification.StatusBarNotification
import java.util.concurrent.ConcurrentHashMap

/**
 * QUÉ HACE: Filtra notificaciones entrantes de mensajería (WhatsApp/Telegram) que contengan
 *           el texto de un mensaje recientemente enviado por Nano.
 * CÓMO FUNCIONA: Mantiene un registro en memoria de los mensajes salientes con marca de tiempo.
 *                Al recibir una notificación, si el texto del último mensaje coincide con uno
 *                enviado en los últimos 20 segundos, lo descarta como eco/confirmación.
 * POR QUÉ: Previene que la confirmación de entrega generada por WhatsApp sea clasificada como
 *          un nuevo mensaje entrante, eliminando bucles donde la IA se responde a sí misma.
 */
object OutboundEchoFilter {
    private const val MAX_AGE_MS = 20_000L
    private const val MAX_CAPACITY = 40

    private data class OutboundRecord(val normalized: String, val timestampMs: Long)

    private val recentOutbound = ConcurrentHashMap<String, OutboundRecord>()

    private fun normalize(text: String): String =
        text.trim().lowercase().replace(Regex("""\s+"""), " ")

    /** Registra un mensaje despachado por Nano para prevenir eco. */
    fun recordOutbound(text: String) {
        val clean = normalize(text)
        if (clean.isBlank()) return
        prune()
        recentOutbound[clean] = OutboundRecord(clean, SystemClock.elapsedRealtime())
    }

    /** Comprueba si el texto entrante coincide con un envío reciente de Nano. */
    fun isEchoText(incomingText: String): Boolean {
        val clean = normalize(incomingText)
        if (clean.isBlank()) return false
        prune()
        val now = SystemClock.elapsedRealtime()
        for ((_, record) in recentOutbound) {
            if (now - record.timestampMs > MAX_AGE_MS) continue
            if (clean == record.normalized ||
                (clean.length > 10 && record.normalized.contains(clean)) ||
                (record.normalized.length > 10 && clean.contains(record.normalized))
            ) {
                return true
            }
        }
        return false
    }

    /** Comprueba si la notificación entrante contiene un mensaje saliente reciente. */
    fun isEcho(sbn: StatusBarNotification): Boolean {
        val notification = sbn.notification ?: return false
        val extras = notification.extras ?: return false

        // 1. Verificar último mensaje en MessagingStyle
        val messages = Notification.MessagingStyle.Message.getMessagesFromBundleArray(
            extras.getParcelableArray(Notification.EXTRA_MESSAGES),
        )
        val lastText = messages?.lastOrNull()?.text?.toString()
        if (!lastText.isNullOrBlank() && isEchoText(lastText)) {
            return true
        }

        // 2. Verificar texto principal de la notificación
        val mainText = (
            extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
                ?: extras.getCharSequence(Notification.EXTRA_TEXT)
        )?.toString()
        if (!mainText.isNullOrBlank() && isEchoText(mainText)) {
            return true
        }

        return false
    }

    private fun prune() {
        val cutoff = SystemClock.elapsedRealtime() - MAX_AGE_MS
        val iterator = recentOutbound.entries.iterator()
        while (iterator.hasNext()) {
            val entry = iterator.next()
            if (entry.value.timestampMs < cutoff) {
                iterator.remove()
            }
        }
        if (recentOutbound.size > MAX_CAPACITY) {
            recentOutbound.clear()
        }
    }
}
