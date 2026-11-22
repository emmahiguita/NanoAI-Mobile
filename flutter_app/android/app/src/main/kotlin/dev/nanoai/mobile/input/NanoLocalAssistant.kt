package dev.nanoai.mobile.input

import android.content.Context
import dev.nanoai.mobile.NanoApplication
import kotlinx.coroutines.*
import java.util.UUID
import java.util.concurrent.atomic.AtomicBoolean

/**
 * QUÉ HACE: Asistente de escritura conectado con los modelos locales de Nano AI.
 * CÓMO SE CONECTA: Invocado desde NanoKeyboardToolbar al elegir una acción de IA (ortografía, redacción, resumen).
 * POR QUÉ TOMA ESTAS DECISIONES: Ejecuta en Dispatchers.IO sobre modelRuntimeSupervisor sin bloquear UI (< 120 líneas).
 */
internal class NanoLocalAssistant(
    private val context: Context,
    private val onStatusUpdate: (String) -> Unit,
) {
    enum class Action(val label: String, val promptPrefix: String) {
        DRAFT("Redactar", "Redacta un mensaje breve de WhatsApp a partir de la instrucción del usuario."),
        CORRECT("Corregir ortografía", "Corrige la ortografía y gramática del siguiente texto sin cambiar su significado: "),
        IMPROVE("Mejorar redacción", "Mejora la redacción y claridad del siguiente texto: "),
        FORMAL_TONE("Tono formal", "Reescribe el siguiente texto en un tono profesional y formal: "),
        SUMMARIZE("Resumir", "Resume brevemente el siguiente texto: "),
        TRANSLATE("Traducir", "Traduce con precisión el siguiente texto al inglés: "),
        CONTINUE("Continuar", "Continúa redactando de manera coherente el siguiente texto: "),
    }

    private val assistantScope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private var activeJob: Job? = null
    private var requestId: String? = null
    private var cancellation: AtomicBoolean? = null

    /** Consume el texto final del motor compartido y cancela por identificador. */
    fun executeAction(action: Action, inputText: String, onResult: (String) -> Boolean) {
        if (activeJob?.isActive == true) {
            onStatusUpdate("Nano ya está redactando.")
            return
        }
        val supervisor = NanoApplication.from(context).modelRuntimeSupervisor
        if (supervisor.status()["loaded"] != true) {
            onStatusUpdate("Carga un modelo LiteRT en Nano antes de redactar.")
            return
        }

        val id = "nano_ime_${UUID.randomUUID()}"
        val cancelled = AtomicBoolean(false)
        requestId = id
        cancellation = cancelled
        onStatusUpdate("Nano: ${action.label}...")
        activeJob = assistantScope.launch {
            try {
                val result = withContext(Dispatchers.IO) {
                    supervisor.generate(
                        mapOf(
                            "requestId" to id,
                            "prompt" to inputText,
                            "context" to "${action.promptPrefix} Devuelve solo el texto final.",
                            "maxTokens" to 256,
                            "temperature" to 0.3,
                        ),
                        cancelled,
                    ) {}
                }
                if (cancelled.get()) return@launch
                val text = (result["text"] as? String)?.trim().orEmpty()
                when {
                    text.isEmpty() -> onStatusUpdate("El modelo no devolvió texto.")
                    !onResult(text) -> onStatusUpdate("El borrador cambió o el chat ya no está activo.")
                }
            } catch (error: CancellationException) {
                throw error
            } catch (_: Exception) {
                if (!cancelled.get()) onStatusUpdate("No se pudo redactar con el modelo local.")
            } finally {
                if (requestId == id) {
                    requestId = null
                    cancellation = null
                    activeJob = null
                }
            }
        }
    }

    /** Invalida primero el resultado y solicita detener solo la inferencia del teclado. */
    fun cancel() {
        val id = requestId
        requestId = null
        cancellation?.set(true)
        cancellation = null
        activeJob?.cancel()
        activeJob = null
        if (id != null) NanoApplication.from(context).modelRuntimeSupervisor.cancelInference(id)
    }

    /** Libera el alcance del servicio al destruir el teclado. */
    fun dispose() {
        cancel()
        assistantScope.cancel()
    }
}
