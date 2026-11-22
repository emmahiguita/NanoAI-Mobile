package dev.nanoai.mobile.channels

import com.google.ai.edge.litertlm.*

/**
 * Normalizador de turnos conversacionales y verificador de reuso de KV-cache para LiteRT-LM.
 *
 * - QUÉ HACE: Extrae contenido canónico de mensajes (purga notas de calidad y bloques
 *   efímeros de contexto) y compara el historial en GPU contra el historial entrante.
 * - CÓMO FUNCIONA: Ignora <CONTEXTO DEL TURNO> para que los turnos de usuario coincidan
 *   exactamente con el texto persistido en SQLite.
 * - POR QUÉ: Extraído de LiteRtGeneration para respetar SRP y el límite de 200 líneas.
 */
@OptIn(ExperimentalApi::class)
internal object LiteRtHistoryNormalizer {
    private const val DISPATCHED_PREFIX = "[Mensaje despachado por Nano; entrega no verificada]\n"
    private const val CURRENT_MSG_INLINE = "Mensaje actual: "
    private const val CURRENT_MSG_BLOCK = "\nMensaje actual:\n"
    private val CONTEXT_BLOCK_REGEX =
        Regex("""^<CONTEXTO DEL TURNO[^>]*>[\s\S]*?</CONTEXTO DEL TURNO>\s*""")
    private val QUALITY_NOTE_REGEX =
        Regex("""\s*<NOTA_CALIDAD>[\s\S]*?</NOTA_CALIDAD>\s*$""")

    /** Extrae únicamente el mensaje real del usuario sin envoltorios del turno. */
    fun canonicalUserContent(raw: String): String {
        val withoutNote = raw.replace(QUALITY_NOTE_REGEX, "").replace(CONTEXT_BLOCK_REGEX, "").trim()
        val blockIdx = withoutNote.lastIndexOf(CURRENT_MSG_BLOCK)
        if (blockIdx >= 0) {
            return withoutNote.substring(blockIdx + CURRENT_MSG_BLOCK.length).trim()
        }
        if (withoutNote.startsWith(CURRENT_MSG_INLINE)) {
            return withoutNote.removePrefix(CURRENT_MSG_INLINE).trim()
        }
        val inlineIdx = withoutNote.lastIndexOf("\n$CURRENT_MSG_INLINE")
        if (inlineIdx >= 0) {
            return withoutNote.substring(inlineIdx + 1 + CURRENT_MSG_INLINE.length).trim()
        }
        return withoutNote
    }

    /** Normaliza la respuesta del asistente tomando la opción principal antes de `||`. */
    fun canonicalAssistantContent(raw: String): String =
        raw.removePrefix(DISPATCHED_PREFIX).substringBefore("||").trim()

    fun canonicalTurn(turn: LiteRtGeneration.Turn): LiteRtGeneration.Turn =
        if (turn.role == "user") LiteRtGeneration.Turn("user", canonicalUserContent(turn.content))
        else LiteRtGeneration.Turn("assistant", canonicalAssistantContent(turn.content))

    /**
     * Comprueba si el historial en GPU coincide con el historial válido de SQLite.
     */
    fun canReuseHistory(
        expected: List<LiteRtGeneration.Turn>,
        incoming: List<LiteRtGeneration.Turn>,
        forceReset: Boolean = false,
    ): Boolean {
        if (forceReset) return false
        val normExpected = expected.map(::canonicalTurn)
        val normIncoming = incoming.map(::canonicalTurn)
        if (normExpected == normIncoming) return true
        return normIncoming.isNotEmpty() &&
            normExpected.size > normIncoming.size &&
            normExpected.takeLast(normIncoming.size) == normIncoming
    }

    /** Parsea el historial deserializado recibido por MethodChannel. */
    fun parseHistory(raw: Any?): List<LiteRtGeneration.Turn> = (raw as? List<*>)?.mapNotNull { value ->
        val row = value as? Map<*, *> ?: return@mapNotNull null
        val content = row["content"] as? String ?: return@mapNotNull null
        when (val role = row["role"]) {
            "user", "assistant", "model" -> LiteRtGeneration.Turn(if (role == "user") "user" else "assistant", content)
            else -> null
        }
    } ?: emptyList()

    /** Construye la configuración de la sesión nativa de Conversation para LiteRT. */
    fun createConfig(
        modelPath: String?,
        system: String?,
        cleanHistory: List<LiteRtGeneration.Turn>,
        temperature: Double,
        topP: Double,
        maxTokens: Int,
    ): ConversationConfig {
        val topK = if (modelPath?.contains("qwen", ignoreCase = true) == true) 40 else 64
        return ConversationConfig(
            systemInstruction = system?.let { Contents.of(it) },
            initialMessages = cleanHistory.map {
                if (it.role == "user") Message.user(it.content) else Message.model(it.content)
            },
            samplerConfig = SamplerConfig(topK, topP, temperature),
            automaticToolCalling = false,
            maxOutputToken = maxTokens,
            thinkingConfig = ThinkingConfig(enableThinking = false),
        )
    }
}
