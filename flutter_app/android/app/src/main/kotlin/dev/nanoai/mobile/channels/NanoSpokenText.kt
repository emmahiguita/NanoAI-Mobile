package dev.nanoai.mobile.channels

import android.speech.tts.TextToSpeech

/** Limpia el texto y respeta el límite del motor sin cortar frases cuando es posible. */
internal object NanoSpokenText {
    fun clean(raw: String): String {
        var clean = raw.trim()
        if (clean.isEmpty()) return ""

        // 1. Elimina bloques de código Markdown ``` ... ```
        clean = clean.replace(Regex("```[\\s\\S]*?```"), " ")
        // 2. Elimina fragmentos inline de código `...`
        clean = clean.replace(Regex("`([^`]+)`"), "$1")
        // 3. Elimina negritas y cursivas (**texto**, *texto*, __texto__, _texto_)
        clean = clean.replace(Regex("\\*\\*([^*]+)\\*\\*"), "$1")
        clean = clean.replace(Regex("\\*([^*]+)\\*"), "$1")
        clean = clean.replace(Regex("__([^_]+)__"), "$1")
        clean = clean.replace(Regex("_([^_]+)_"), "$1")
        // 4. Encabezados Markdown (# Título -> Título.)
        clean = clean.replace(Regex("^#+\\s*", RegexOption.MULTILINE), "")
        // 5. Viñetas y listas numéricas
        clean = clean.replace(Regex("^[ \\t]*(?:[\\*\\-•]|\\d{1,2}[.)])[ \\t]+", RegexOption.MULTILINE), "")
        // 6. Enlaces Markdown [texto](url) -> texto
        clean = clean.replace(Regex("\\[([^\\]]+)\\]\\([^\\)]+\\)"), "$1")
        // 7. URLs directas -> enlace web
        clean = clean.replace(Regex("https?://\\S+"), "enlace")
        // 8. Normaliza saltos y espacios para pausas de respiración naturales
        clean = NanoSpokenNumbers.expand(clean)
        clean = clean.replace(Regex("[•·|]+"), " ")
        clean = clean.replace(Regex("(?:\\.{2,}|…)"), ".")
        clean = clean.lineSequence().map { it.trim() }.filter { it.isNotEmpty() }
            .joinToString("\n")
            .replace(Regex("([.!?])\\n+"), "$1 ")
            .replace(Regex("\\n+"), ". ")
            .replace(Regex("[ \\t]+"), " ")
            .trim()
        if (clean.isNotEmpty() && !clean.endsWith(".") && !clean.endsWith("?") && !clean.endsWith("!")) {
            clean += "."
        }
        return clean
    }

    /**
     * Divide el texto en bloques por oración para baja latencia en TTS:
     * El primer bloque es corto (<= 180 caracteres) para que la voz empiece a sonar
     * en ~250 ms mientras los bloques siguientes se sintetizan en segundo plano (QUEUE_ADD).
     */
    fun chunks(text: String): List<String> {
        val normalized = text.trim()
        if (normalized.isEmpty()) return emptyList()
        val hardMax = TextToSpeech.getMaxSpeechInputLength().coerceAtMost(3500)
        val sentences = normalized.split(Regex("(?<=[.!?])\\s+"))
            .map { it.trim() }
            .filter { it.isNotEmpty() }
        if (sentences.size <= 1 && normalized.length <= 220) {
            return listOf(normalized)
        }

        val chunks = mutableListOf<String>()
        val buffer = StringBuilder()
        for (sentence in sentences) {
            val targetMax = if (chunks.isEmpty()) 180 else 320
            if (buffer.isNotEmpty() && buffer.length + 1 + sentence.length > targetMax) {
                chunks.add(buffer.toString())
                buffer.clear()
            }
            if (sentence.length > hardMax) {
                if (buffer.isNotEmpty()) {
                    chunks.add(buffer.toString())
                    buffer.clear()
                }
                var start = 0
                while (start < sentence.length) {
                    val end = (start + hardMax).coerceAtMost(sentence.length)
                    chunks.add(sentence.substring(start, end).trim())
                    start = end
                }
            } else {
                if (buffer.isNotEmpty()) buffer.append(' ')
                buffer.append(sentence)
            }
        }
        if (buffer.isNotEmpty()) chunks.add(buffer.toString())
        return chunks
    }

}
