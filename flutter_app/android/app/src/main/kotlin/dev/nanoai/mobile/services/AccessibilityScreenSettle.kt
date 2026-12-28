package dev.nanoai.mobile.services

import android.accessibilityservice.AccessibilityService
import android.os.Handler
import android.os.SystemClock
import java.util.concurrent.atomic.AtomicBoolean

/**
 * QUÉ HACE: sincroniza acciones del agente con el estado real de la UI mediante
 * espera adaptativa por silencio de eventos (`waitForSettle`) y búsqueda con scroll
 * acotado (`scrollToText`).
 *
 * CÓMO FUNCIONA: registra un listener temporal en [AgentAccessibilityBridge] que
 * reinicia un temporizador de silencio (`quietMs`) cada vez que llega un evento de
 * ventana/contenido, resolviendo tan pronto como la UI se estabiliza o expira `timeoutMs`.
 *
 * POR QUÉ EXISTE: sustituye esperas ciegas (`sleep`) por sincronización reactiva de
 * baja latencia y liberación determinista de callbacks (SRP, < 115 líneas).
 */
internal object AccessibilityScreenSettle {

    /**
     * Espera a que transcurran [quietMs] sin eventos de accesibilidad, con techo [timeoutMs].
     * Garantiza invocación única de [onDone] y limpia listeners/runnables al finalizar.
     */
    fun waitForSettle(
        mainHandler: Handler,
        quietMs: Long = 260L,
        timeoutMs: Long = 2200L,
        onDone: (Map<String, Any?>) -> Unit,
    ) {
        val quiet = quietMs.coerceIn(80L, 1200L)
        val timeout = timeoutMs.coerceIn(250L, 6000L)
        val startedAt = SystemClock.elapsedRealtime()
        val completed = AtomicBoolean(false)
        var eventCount = 0

        lateinit var listener: AccessibilityEventListener
        lateinit var quietRunnable: Runnable
        lateinit var deadlineRunnable: Runnable

        fun finish(settled: Boolean) {
            if (!completed.compareAndSet(false, true)) return
            mainHandler.removeCallbacks(quietRunnable)
            mainHandler.removeCallbacks(deadlineRunnable)
            AgentAccessibilityBridge.removeListener(listener)
            val elapsed = SystemClock.elapsedRealtime() - startedAt
            val pkg = AgentAccessibilityBridge.lastEvent?.packageName.orEmpty()
            mainHandler.post {
                onDone(
                    mapOf(
                        "settled" to settled,
                        "elapsedMs" to elapsed,
                        "eventsObserved" to eventCount,
                        "packageName" to pkg,
                    ),
                )
            }
        }

        quietRunnable = Runnable { finish(settled = true) }
        deadlineRunnable = Runnable { finish(settled = false) }
        listener = AccessibilityEventListener {
            if (completed.get()) return@AccessibilityEventListener
            eventCount++
            mainHandler.removeCallbacks(quietRunnable)
            mainHandler.postDelayed(quietRunnable, quiet)
        }

        AgentAccessibilityBridge.addListener(listener)
        mainHandler.postDelayed(quietRunnable, quiet)
        mainHandler.postDelayed(deadlineRunnable, timeout)
    }

    /**
     * Busca [query] en pantalla; si no aparece, desplaza en [direction] de forma asíncrona
     * hasta [maxSwipes] veces (máx. 8) esperando estabilización breve entre pasos.
     */
    fun scrollToText(
        service: AccessibilityService,
        mainHandler: Handler,
        query: String,
        direction: String = "down",
        maxSwipes: Int = 5,
        onDone: (Map<String, Any?>) -> Unit,
    ) {
        val limit = maxSwipes.coerceIn(1, 8)
        val completed = AtomicBoolean(false)

        fun done(found: Boolean, swipes: Int, match: Map<String, Any?>?) {
            if (!completed.compareAndSet(false, true)) return
            mainHandler.post {
                onDone(
                    mapOf(
                        "found" to found,
                        "swipes" to swipes,
                        "query" to query,
                        "match" to match,
                    ),
                )
            }
        }

        fun step(attempt: Int) {
            if (AgentAccessibilityBridge.service !== service) {
                done(found = false, swipes = attempt, match = null)
                return
            }
            val matches = AccessibilityNodeFinder.findText(service, query, 1)
            if (matches.isNotEmpty()) {
                done(found = true, swipes = attempt, match = matches.first())
                return
            }
            if (attempt >= limit) {
                done(found = false, swipes = attempt, match = null)
                return
            }
            val moved = AccessibilityUniversalGestures.scrollNode(service, direction)
            if (!moved) {
                done(found = false, swipes = attempt, match = null)
                return
            }
            waitForSettle(mainHandler, quietMs = 220L, timeoutMs = 900L) {
                step(attempt + 1)
            }
        }

        mainHandler.post { step(0) }
    }
}
