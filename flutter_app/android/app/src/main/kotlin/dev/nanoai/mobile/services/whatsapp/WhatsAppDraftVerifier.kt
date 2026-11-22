package dev.nanoai.mobile.services.whatsapp

import android.view.accessibility.AccessibilityNodeInfo

/**
 * QUÉ HACE: Comprueba el contenido real del editor antes del clic autorizado en WhatsApp.
 * CÓMO FUNCIONA: Verifica visibilidad, estado editable y coincidencia de texto tolerante a espacios/concatenación.
 * POR QUÉ: Evita falsos negativos cuando el borrador tiene espacios al final o prefijos previos (< 40 líneas).
 */
internal object WhatsAppDraftVerifier {
    fun matches(root: AccessibilityNodeInfo, expected: String): Boolean {
        if (expected.isBlank()) return false
        val pkg = root.packageName?.toString() ?: return false
        if (pkg != "com.whatsapp" && pkg != "com.whatsapp.w4b") return false
        val editors = root.findAccessibilityNodeInfosByViewId("$pkg:id/entry").orEmpty()
        val cleanExpected = expected.replace("\r\n", "\n").trim()
        return try {
            editors.singleOrNull()?.let { editor ->
                if (!editor.isVisibleToUser || !editor.isEditable || !editor.isEnabled ||
                    editor.isPassword || editor.isShowingHintText || editor.windowId != root.windowId) {
                    return@let false
                }
                val currentText = editor.text?.toString()?.replace("\r\n", "\n")?.trim().orEmpty()
                currentText == cleanExpected || currentText.contains(cleanExpected)
            } == true
        } finally {
            editors.forEach(AccessibilityNodeInfo::recycle)
        }
    }
}
