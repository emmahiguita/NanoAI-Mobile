package dev.nanoai.mobile.services.whatsapp

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import dev.nanoai.mobile.services.AgentAccessibilityBridge

/**
 * QUÉ HACE: Despacha el mismo texto a múltiples contactos verificados en cascada híbrida:
 *           (1) Resolución asíncrona en hilo secundario (evita ANR con 295+ contactos).
 *           (2) Envío silencioso en segundo plano (0 ms) con `RemoteInput` cuando hay notificación activa.
 *           (3) Encadenamiento rápido (`Fast-Chain`) resiliente en WhatsApp para los restantes:
 *               si un contacto individual falla o no tiene vínculo, la cola CONTINÚA con los demás.
 */
internal class WhatsAppSequentialSender(private val context: Context) {
    private val main = Handler(Looper.getMainLooper())

    data class Outcome(val recipient: String, val status: String, val detail: String = "") {
        fun toMap() = mapOf("recipient" to recipient, "status" to status, "detail" to detail)
    }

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
        Thread {
            val batch = WhatsAppBulkRecipientResolver.resolveAll(context, unique, pkg)
            val unresolved = batch.unresolved.map { Outcome(it.recipient, it.status, it.detail) }
            main.post {
                if (batch.resolved.isEmpty()) {
                    Log.w(TAG, "Ningún destinatario válido para difusión (${unresolved.size} sin resolver)")
                    onDone(false, unresolved)
                    return@post
                }
                Log.i(TAG, "Resueltos ${batch.resolved.size}/${unique.size} destinatarios (${unresolved.size} omitidos)")
                dispatchResolved(batch.resolved, unresolved, text, pkg, onDone)
            }
        }.start()
    }

    private fun dispatchResolved(
        links: List<Pair<String, WhatsAppContactLink>>,
        unresolved: List<Outcome>,
        text: String,
        pkg: String,
        onDone: (Boolean, List<Outcome>) -> Unit,
    ) {
        val done = unresolved.toMutableList()
        val remainingUiLinks = mutableListOf<Pair<String, WhatsAppContactLink>>()
        dispatchSilentStep(links, 0, remainingUiLinks, text, pkg, done, onDone)
    }

    private fun dispatchSilentStep(
        links: List<Pair<String, WhatsAppContactLink>>,
        index: Int,
        remainingUiLinks: MutableList<Pair<String, WhatsAppContactLink>>,
        text: String,
        pkg: String,
        done: MutableList<Outcome>,
        onDone: (Boolean, List<Outcome>) -> Unit,
    ) {
        if (index >= links.size) {
            if (remainingUiLinks.isEmpty()) {
                Log.i(TAG, "Todos los destinatarios válidos (${links.size}) despachados en 2do plano")
                onDone(true, done)
            } else {
                sendNextFastChain(remainingUiLinks, 0, text, pkg, done, onDone)
            }
            return
        }
        val pair = links[index]
        if (WhatsAppSilentNotificationSender.trySend(pair.second, text, pkg)) {
            done += Outcome(pair.first, "sent_silent", "Enviado en 2do plano sin abrir WhatsApp (RemoteInput).")
            val delay = if (index < links.lastIndex) WhatsAppCadenceController.nextSilentHopMs(index + 1) else 0L
            main.postDelayed(
                { dispatchSilentStep(links, index + 1, remainingUiLinks, text, pkg, done, onDone) },
                delay,
            )
        } else {
            remainingUiLinks += pair
            dispatchSilentStep(links, index + 1, remainingUiLinks, text, pkg, done, onDone)
        }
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
            val anySuccess = done.any { it.status == "sent" || it.status == "sent_silent" }
            onDone(anySuccess, done)
            return
        }
        val (requested, link) = links[index]
        val isLast = index == links.lastIndex
        val name = link.displayName.ifBlank { link.phoneDigits }
        val alias = listOf(name, "$name (Tú)", "$name (You)").joinToString(",")
        Log.i(TAG, "Fast-Chain ${index + 1}/${links.size} a $name (${link.jid}) [returnToNano=$isLast]")

        val launchContext = AgentAccessibilityBridge.service ?: context
        val opened = WhatsAppTextSendBackend(launchContext).openChat(
            contact = link.jid,
            text = text,
            requestedPackage = pkg,
            autoSend = true,
            expectedAliasOverride = alias,
            returnToNano = isLast,
        ) { success, message ->
            main.post {
                done += Outcome(requested, if (success) "sent" else "failed", message)
                if (isLast) {
                    if (!success) AgentAccessibilityBridge.service?.let(WhatsAppReturnController::schedule)
                    awaitReturn(SystemClock.elapsedRealtime() + RETURN_WAIT_MS) {
                        val anySuccess = done.any { it.status == "sent" || it.status == "sent_silent" }
                        onDone(anySuccess, done)
                    }
                } else {
                    val hopDelay = WhatsAppCadenceController.nextTextHopMs(index + 1)
                    main.postDelayed({ sendNextFastChain(links, index + 1, text, pkg, done, onDone) }, hopDelay)
                }
            }
        }
        if (!opened.ok) {
            done += Outcome(requested, "failed", opened.message)
            if (isLast) {
                val anySuccess = done.any { it.status == "sent" || it.status == "sent_silent" }
                onDone(anySuccess, done)
            } else {
                val hopDelay = WhatsAppCadenceController.nextTextHopMs(index + 1)
                main.postDelayed({ sendNextFastChain(links, index + 1, text, pkg, done, onDone) }, hopDelay)
            }
        }
    }

    private fun awaitReturn(deadline: Long, next: () -> Unit) {
        if (!WhatsAppReturnController.isReturning || SystemClock.elapsedRealtime() > deadline) {
            main.postDelayed(next, 120L)
        } else {
            main.postDelayed({ awaitReturn(deadline, next) }, POLL_MS)
        }
    }

    private companion object {
        const val TAG = "nanoagent_sequence"
        const val RETURN_WAIT_MS = 5_000L
        const val POLL_MS = 120L
        const val CHAIN_HOP_MS = 1_200L
    }
}
