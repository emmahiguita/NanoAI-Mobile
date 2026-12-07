package dev.nanoai.mobile.channels

import android.os.Handler
import android.os.Looper
import dev.nanoai.mobile.services.AgentAccessibilityBridge
import dev.nanoai.mobile.services.AgentAccessibilityService
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * QUÉ HACE: ejecuta una acción sobre el [AgentAccessibilityService] y responde a Flutter.
 * CÓMO FUNCIONA: si la llamada llega por el hilo principal, reintenta con `postDelayed`
 * mientras el servicio se re-vincula; si llega desde otro hilo, espera con un latch.
 * POR QUÉ EXISTE: los `AccessibilityNodeInfo` solo son válidos en el hilo principal y
 * bloquear ese hilo provoca ANR. Se separó de [AgentChannelHandler] (SRP).
 */
internal class AgentServiceDispatcher(private val main: Handler) {

    companion object {
        /** Intentos máximos mientras Android re-vincula el servicio (~1 s en total). */
        private const val REBIND_RETRIES = 4
        private const val REBIND_RETRY_DELAY_MS = 250L
        private const val SERVICE_OFF_MSG =
            "AgentAccessibilityService no conectado — activarlo en Ajustes → Accesibilidad"
    }

    /** Punto de entrada: elige la estrategia según el hilo actual. */
    fun <T> run(result: MethodChannel.Result, block: (AgentAccessibilityService) -> T) {
        // Flutter entrega MethodChannel en el main de Android: camino normal sin bloqueo.
        if (Looper.myLooper() == Looper.getMainLooper()) {
            retryOnMain(result, 0, block)
        } else {
            runFromWorker(result, block)
        }
    }

    /**
     * Reintenta en el main sin bloquearlo: cada intento vuelve al looper con
     * `postDelayed`, así Android sigue procesando toques mientras el servicio vuelve.
     */
    private fun <T> retryOnMain(
        result: MethodChannel.Result,
        attempt: Int,
        block: (AgentAccessibilityService) -> T,
    ) {
        val current = AgentAccessibilityBridge.service
        if (current == null) {
            // El bridge queda null ~100-500 ms al recrear MainActivity (onUnbind → onServiceConnected).
            if (attempt < REBIND_RETRIES) {
                main.postDelayed({ retryOnMain(result, attempt + 1, block) }, REBIND_RETRY_DELAY_MS)
            } else {
                result.error("SERVICE_OFF", SERVICE_OFF_MSG, null)
            }
            return
        }
        try {
            result.success(block(current))
        } catch (e: Exception) {
            result.error("AGENT_ERR", e.message ?: "error", null)
        }
    }

    /**
     * Ruta defensiva para llamadas desde un hilo secundario: aquí sí es seguro dormir,
     * porque no se bloquea el main. La acción se publica en el main y se espera con latch.
     */
    private fun <T> runFromWorker(result: MethodChannel.Result, block: (AgentAccessibilityService) -> T) {
        var current = AgentAccessibilityBridge.service
        var attempt = 0
        while (current == null && attempt < REBIND_RETRIES) {
            Thread.sleep(REBIND_RETRY_DELAY_MS)
            current = AgentAccessibilityBridge.service
            attempt++
        }
        val service = current ?: run {
            result.error("SERVICE_OFF", SERVICE_OFF_MSG, null)
            return
        }
        // El latch garantiza visibilidad (happens-before) de value/failure entre hilos.
        val latch = CountDownLatch(1)
        var value: Any? = null
        var failure: Exception? = null
        main.post {
            try {
                value = block(service)
            } catch (e: Exception) {
                failure = e
            } finally {
                latch.countDown()
            }
        }
        val done = try {
            latch.await(10, TimeUnit.SECONDS)
        } catch (e: InterruptedException) {
            Thread.currentThread().interrupt()
            false
        }
        when {
            !done -> result.error("TIMEOUT", "agente no respondió en 10s", null)
            failure != null -> result.error("AGENT_ERR", failure?.message ?: "error", null)
            else -> result.success(value)
        }
    }
}
