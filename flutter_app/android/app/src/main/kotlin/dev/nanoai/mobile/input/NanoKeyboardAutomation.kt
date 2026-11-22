package dev.nanoai.mobile.input

import android.os.Looper
import android.view.inputmethod.ExtractedTextRequest
import java.lang.ref.WeakReference

/** Respaldo local para reemplazar texto con el IME Nano ya seleccionado. */
internal object NanoKeyboardAutomation {
    private var active: WeakReference<NanoInputMethodService>? = null

    /** Conserva una referencia débil al teclado de este proceso. */
    fun attach(service: NanoInputMethodService) { active = WeakReference(service) }

    /** Revoca la instancia que Android está destruyendo. */
    fun detach(service: NanoInputMethodService) {
        if (active?.get() === service) active = null
    }

    /** Reemplaza una sola vez si paquete, id nativo y texto anterior coinciden. */
    fun replace(
        packageName: String, resourceId: String, previous: String, text: String,
        isCurrentTarget: () -> Boolean,
    ): Boolean {
        if (Looper.myLooper() != Looper.getMainLooper()) return false
        val service = active?.get() ?: return false
        val editor = service.currentInputEditorInfo ?: return false
        val connection = service.currentInputConnection ?: return false
        val prefix = "$packageName:id/"
        if (editor.packageName != packageName || !resourceId.startsWith(prefix) ||
            service.isSensitive(editor.inputType) || editor.fieldId == 0) return false
        val fieldId = try {
            service.packageManager.getResourcesForApplication(packageName)
                .getIdentifier(resourceId.removePrefix(prefix), "id", packageName)
        } catch (_: Exception) { return false }
        if (fieldId != editor.fieldId) return false
        val current = connection.getExtractedText(ExtractedTextRequest(), 0) ?: return false
        fun stillBound() = service.currentInputEditorInfo === editor &&
            service.currentInputConnection === connection && isCurrentTarget()
        if (current.startOffset != 0 || current.partialStartOffset >= 0 ||
            current.text?.toString() != previous || !stillBound()) return false
        connection.beginBatchEdit()
        try {
            if (!connection.setSelection(0, previous.length) || !stillBound()) return false
            if (connection.commitText(text, 1)) return true
            if (stillBound()) connection.setSelection(current.selectionStart, current.selectionEnd)
            return false
        } finally {
            connection.endBatchEdit()
        }
    }
}
