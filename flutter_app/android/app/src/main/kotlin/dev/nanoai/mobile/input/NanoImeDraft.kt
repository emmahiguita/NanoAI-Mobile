package dev.nanoai.mobile.input

import android.view.inputmethod.ExtractedTextRequest
import android.view.inputmethod.InputConnection

/** Captura texto y cursor juntos para evitar duplicar o sobrescribir otro borrador. */
internal class NanoImeDraft private constructor(
    private val original: String,
    private val offset: Int,
    private val cursorStart: Int,
    private val cursorEnd: Int,
    private val start: Int,
    private val end: Int,
) {
    val text: String get() = original.substring(start, end)

    /** Revalida el editor y reemplaza la seleccion usando el IME, sin enviar mensajes. */
    fun replace(connection: InputConnection, result: String): Boolean {
        val current = connection.getExtractedText(ExtractedTextRequest(), 0) ?: return false
        if (current.startOffset != offset || current.text.toString() != original ||
            current.selectionStart != cursorStart || current.selectionEnd != cursorEnd
        ) return false
        connection.beginBatchEdit()
        try {
            if (!connection.setSelection(offset + start, offset + end)) return false
            if (connection.commitText(result, 1)) return true
            connection.setSelection(offset + cursorStart, offset + cursorEnd)
            return false
        } finally {
            connection.endBatchEdit()
        }
    }

    companion object {
        /** Usa la seleccion, o todo el borrador cuando el editor entrega el campo completo. */
        fun capture(connection: InputConnection): NanoImeDraft? {
            val state = connection.getExtractedText(ExtractedTextRequest(), 0) ?: return null
            val original = state.text?.toString() ?: return null
            if (original.length > 2000 || state.startOffset < 0 ||
                state.selectionStart !in 0..original.length ||
                state.selectionEnd !in 0..original.length
            ) return null
            val low = minOf(state.selectionStart, state.selectionEnd)
            val high = maxOf(state.selectionStart, state.selectionEnd)
            if (low == high && (state.startOffset != 0 || state.partialStartOffset >= 0)) return null
            val start = if (low == high) 0 else low
            val end = if (low == high) original.length else high
            if (original.substring(start, end).isBlank()) return null
            return NanoImeDraft(original, state.startOffset, state.selectionStart, state.selectionEnd, start, end)
        }
    }
}
