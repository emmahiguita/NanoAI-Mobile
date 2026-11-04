package dev.nanoai.mobile.services.whatsapp

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import dev.nanoai.mobile.services.AgentAccessibilityBridge

/**
 * QUÉ HACE: Despacha el mismo texto a múltiples contactos verificados en cascada híbrida:
 *           (1) Envío silencioso en segundo plano (0 ms, sin abrir WhatsApp) si el destinatario
 *               tiene una notificación activa con `RemoteInput` en [WhatsAppSilentNotificationSender].
 *           (2) Encadenamiento rápido (`Fast-Chain`) en una única sesión de WhatsApp para los
 *               contactos restantes: cambia directamente del chat 1 al chat 2 dentro de WhatsApp
 *               sin volver a Nano AI en los pasos intermedios (`returnToNano = false`) y regresa
 *               a Nano AI únicamente al finalizar el último destinatario (`returnToNano = true`).
 * POR QUÉ: Elimina las transiciones redundantes Nano ↔ WhatsApp entre contactos y evita abrir
 *          WhatsApp por completo cuando el canal de respuesta rápida de Android está activo.
 */
internal class WhatsAppSequentialSender(private val context: Context) {
    private val main = Handler(Looper.getMainLooper())

    /** Estado por destinatario que se devuelve a Flutter. */
    data class Outcome(val recipient: String, val status: String, val detail: String = "") {
        fun toMap() = mapOf("recipient" to recipient, "status" to status, "detail" to detail)
    }

    /**
     * Pre-verifica todos los destinatarios en `ContactsContract.Data` y ejecuta el despacho
     * híbrido (0 ms por `RemoteInput` cuando está disponible, o `Fast-Chain` en 1 sola apertura).
     */
    fun send(
        recipients: List<String>,
        text: String,
        pkg: String,
        onDone: (ok: Boolean, outcomes: List<Outcome>) -> Unit,
    ) {
        val unique = recipients.map(String::trim).filter(String::isNotEmpty).distinct()
        if (unique.isEmpty() || text.isBlank()) {
            onDone(false, listOf(Outcome("", "invalid", "Faltan destinatarios o texto.")))
            return
        }
        val links = mutableListOf<Pair<String, WhatsAppContactLink>>()
        val preflight = unique.map { name ->
            when (val r = WhatsAppContactLinkResolver.resolve(context, name, pkg)) {
                is WhatsAppLinkResult.Found -> {
                    links += name to r.link
                    Outcome(name, "resolved", r.link.jid)
                }
                is WhatsAppLinkResult.Ambiguous ->
                    Outcome(name, "ambiguous", "${r.count} cuentas de WhatsApp con ese nombre.")
                WhatsAppLinkResult.NotFound ->
                    Outcome(name, "not_linked", "Sin vínculo de WhatsApp en la agenda.")
            }
        }
        if (links.size != unique.size) {
            Log.w(TAG, "Preverificación fallida; no se envía a nadie: $preflight")
            onDone(false, preflight)
            return
        }
        Log.i(TAG, "Preverificación OK: ${links.joinToString { "${it.first}→${it.second.jid}" }}")

        val done = mutableListOf<Outcome>()
        val remainingUiLinks = mutableListOf<Pair<String, WhatsAppContactLink>>()
        for (pair in links) {
            if (WhatsAppSilentNotificationSender.trySend(pair.second, text, pkg)) {
                done += Outcome(pair.first, "sent_silent", "Enviado en 2do plano sin abrir WhatsApp (RemoteInput).")
            } else {
                remainingUiLinks += pair
            }
        }
        if (remainingUiLinks.isEmpty()) {
            Log.i(TAG, "Todos los destinatarios (${done.size}) fueron despachados en 2do plano sin abrir WhatsApp")
            onDone(true, done)
            return
        }
        sendNextFastChain(remainingUiLinks, 0, text, pkg, done, onDone)
    }

    private fun sendNextFastChain(
        links: List<Pair<String, WhatsAppContactLink>>,
        index: Int,
        text: String,
        pkg: String,
        done: MutableList<Outcome>,
        onDone: (Boolean, List<Outcome>) -> Unit,
    ) {
        if (index >= links.size) {
            onDone(true, done)
            return
        }
        val (requested, link) = links[index]
        val isLast = index == links.lastIndex
        val name = link.displayName
        val alias = listOf(name, "$name (Tú)", "$name (You)").joinToString(",")
        Log.i(TAG, "Fast-Chain ${index + 1}/${links.size} a $name (${link.jid}) [returnToNano=$isLast]")

        val launchContext = AgentAccessibilityBridge.service ?: context
        val opened = WhatsAppTextSendBackend(launchContext).openChat(
            contact = link.phoneDigits,
            text = text,
            requestedPackage = pkg,
            autoSend = true,
            expectedAliasOverride = alias,
            returnToNano = isLast,
        ) { success, message ->
            main.post {
                done += Outcome(requested, if (success) "sent" else "failed", message)
                if (!success) {
                    if (!isLast) AgentAccessibilityBridge.service?.let(WhatsAppReturnController::schedule)
                    return@post finishWithRemaining(links, index + 1, done, onDone)
                }
                if (isLast) {
                    awaitReturn(SystemClock.elapsedRealtime() + RETURN_WAIT_MS) {
                        onDone(true, done)
                    }
                } else {
                    main.postDelayed(
                        { sendNextFastChain(links, index + 1, text, pkg, done, onDone) },
                        CHAIN_HOP_MS,
                    )
                }
            }
        }
        if (!opened.ok) {
            done += Outcome(requested, "failed", opened.message)
            finishWithRemaining(links, index + 1, done, onDone)
        }
    }

    private fun awaitReturn(deadline: Long, next: () -> Unit) {
        if (!WhatsAppReturnController.isReturning || SystemClock.elapsedRealtime() > deadline) {
            main.postDelayed(next, 120L)
        } else {
            main.postDelayed({ awaitReturn(deadline, next) }, POLL_MS)
        }
    }

    private fun finishWithRemaining(
        links: List<Pair<String, WhatsAppContactLink>>,
        from: Int,
        done: MutableList<Outcome>,
        onDone: (Boolean, List<Outcome>) -> Unit,
    ) {
        for (i in from until links.size) done += Outcome(links[i].first, "skipped", "Cola detenida por fallo previo.")
        onDone(false, done)
    }

    private companion object {
        const val TAG = "nanoagent_sequence"
        const val RETURN_WAIT_MS = 5_000L
        const val POLL_MS = 120L
        const val CHAIN_HOP_MS = 180L
    }
}
