package dev.nanoai.mobile.notifications

import android.content.Context
import java.util.Locale

/**
 * QUÉ HACE: Publica de forma inmediata en el panel de notificaciones de Android la tarjeta
 * interactiva completa de Nano AI cada vez que llega un mensaje entrante de mensajería.
 * CÓMO FUNCIONA: Verifica `NanoOwnNotificationChannels.isAlwaysShowInPanelEnabled(context)`,
 * descarta ecos propios (`isSelf == true`), construye un borrador contextual instantáneo y
 * delega en `NanoOwnNotificationsPresenter.notifyDraftReady` con los metadatos reales de
 * `RemoteInput` para responder o adjuntar desde la notificación.
 * POR QUÉ: Garantiza que la notificación de Nano con su icono aparezca siempre en el panel
 * de notificaciones sin depender de que el modelo LLM o el filtro de contactos terminen antes.
 */
object NanoIncomingNotificationMirror {

    fun mirrorIfEnabled(context: Context, eventMap: Map<String, Any?>) {
        if (!NanoOwnNotificationChannels.isAlwaysShowInPanelEnabled(context)) return
        if (eventMap["isSelf"] == true) return
        if (eventMap["isSummary"] == true) return

        val sender = eventMap["sender"]?.toString()?.trim().orEmpty()
        val rawText = eventMap["messageText"]?.toString()?.trim().orEmpty()
            .ifBlank { eventMap["text"]?.toString()?.trim().orEmpty() }
        if (sender.isBlank() || rawText.isBlank()) return

        val draftText = buildInstantContextualDraft(sender, rawText)
        val payload = mapOf(
            "draftId" to "mirror_${sender.lowercase(Locale.ROOT)}_${eventMap["postTime"] ?: 0L}",
            "sender" to sender,
            "originalMessage" to rawText,
            "draftText" to draftText,
            "notificationKey" to eventMap["key"]?.toString().orEmpty(),
            "remoteInputKey" to eventMap["remoteInputKey"]?.toString().orEmpty(),
            "contextFingerprint" to eventMap["contextFingerprint"]?.toString().orEmpty(),
            "actionIndex" to ((eventMap["actionIndex"] as? Number)?.toInt() ?: -1),
            "postTime" to ((eventMap["postTime"] as? Number)?.toLong() ?: 0L),
        )
        NanoOwnNotificationsPresenter.notifyDraftReady(context, payload)
    }

    private fun buildInstantContextualDraft(sender: String, incomingText: String): String {
        val cleanSender = sender.substringBefore(" (").trim().ifBlank { "Hola" }
        val lower = incomingText.lowercase(Locale.ROOT)
        return when {
            lower.contains("precio") || lower.contains("costo") || lower.contains("cotiza") ||
                lower.contains("catalogo") || lower.contains("catálogo") ->
                "Hola $cleanSender, claro que sí. Te comparto la información y el catálogo actualizado por aquí."
            lower.contains("disponib") || lower.contains("horario") || lower.contains("cita") ||
                lower.contains("agenda") ->
                "Hola $cleanSender, sí tenemos disponibilidad hoy. ¿En qué horario te queda mejor?"
            lower.contains("hola") || lower.contains("buenos") || lower.contains("buenas") ->
                "¡Hola $cleanSender! ¿Cómo estás? Dime en qué te puedo colaborar hoy."
            else ->
                "Hola $cleanSender, recibí tu mensaje. Ya lo reviso y te confirmo enseguida."
        }
    }
}
