package dev.nanoai.mobile.services.whatsapp

import android.graphics.Rect
import android.view.accessibility.AccessibilityNodeInfo
import dev.nanoai.mobile.services.AgentAccessibilityBridge
import java.text.Normalizer

/**
 * Utilidades de recorrido e interacción para el selector de contactos de WhatsApp.
 *
 * Conecta la inspección de nodos de accesibilidad con acciones seguras (click nativo
 * o gesto tap de fallback) y normalización de identidades de contactos.
 */
internal object WhatsAppPickerInteractionHelper {

    /**
     * Identifica si un nodo representa una fila de contacto seleccionable.
     * Soporta tanto RadioButton (checkable) como contenedores de fila en WhatsApp.
     */
    fun isSelectableRow(node: AccessibilityNodeInfo): Boolean {
        return node.isClickable || node.isCheckable ||
            node.viewIdResourceName?.endsWith(":id/contactpicker_row_container") == true
    }

    /**
     * Obtiene la clave de límites del ancestro seleccionable más cercano.
     */
    fun rowBoundsKey(node: AccessibilityNodeInfo): String? {
        var current: AccessibilityNodeInfo? = node
        var ownsCurrent = false
        while (current != null) {
            if (isSelectableRow(current)) {
                val bounds = Rect().also(current::getBoundsInScreen)
                if (ownsCurrent) current.recycle()
                return "${bounds.left}:${bounds.top}:${bounds.right}:${bounds.bottom}"
            }
            val parent = current.parent
            if (ownsCurrent) current.recycle()
            current = parent
            ownsCurrent = true
        }
        return null
    }

    /**
     * Ejecuta click nativo o tap táctil en la fila seleccionable.
     * Si ya está marcado (isChecked), no lo toca para evitar deseleccionarlo.
     */
    fun performClickOrTap(node: AccessibilityNodeInfo): Boolean {
        var current: AccessibilityNodeInfo? = node
        var ownsCurrent = false
        while (current != null) {
            if (isSelectableRow(current)) {
                if (current.isCheckable && current.isChecked) {
                    if (ownsCurrent) current.recycle()
                    return true
                }
                val clicked = current.performAction(AccessibilityNodeInfo.ACTION_CLICK)
                if (clicked) {
                    if (ownsCurrent) current.recycle()
                    return true
                }
                val bounds = Rect().also(current::getBoundsInScreen)
                val tapped = AgentAccessibilityBridge.service?.tapAt(bounds.centerX(), bounds.centerY()) ?: false
                if (ownsCurrent) current.recycle()
                return tapped
            }
            val parent = current.parent
            if (ownsCurrent) current.recycle()
            current = parent
            ownsCurrent = true
        }
        return false
    }

    /**
     * Determina si el nodo está en la parte inferior de la pantalla (área de botones de acción).
     */
    fun isBottomControl(root: AccessibilityNodeInfo, node: AccessibilityNodeInfo): Boolean {
        val rootBounds = Rect().also(root::getBoundsInScreen)
        val nodeBounds = Rect().also(node::getBoundsInScreen)
        return rootBounds.height() > 0 && !nodeBounds.isEmpty &&
            nodeBounds.centerY() >= rootBounds.top + (rootBounds.height() * 0.55f)
    }

    /**
     * Extrae texto, descripción y pista de un nodo de accesibilidad.
     */
    fun nodeValues(node: AccessibilityNodeInfo): List<String> = listOfNotNull(
        node.text?.toString(),
        node.contentDescription?.toString(),
        node.hintText?.toString(),
    )

    /**
     * Recorre el árbol de accesibilidad liberando inmediatamente cada hijo.
     */
    fun walk(root: AccessibilityNodeInfo, predicate: (AccessibilityNodeInfo) -> Boolean): Boolean {
        if (predicate(root)) return true
        for (index in 0 until root.childCount) {
            val child = root.getChild(index) ?: continue
            try {
                if (walk(child, predicate)) return true
            } finally {
                child.recycle()
            }
        }
        return false
    }

    /**
     * Normaliza la identidad de un contacto eliminando caracteres de control,
     * sufijos como '(Tú)' o '(You)' y diacríticos.
     */
    fun normalizeIdentity(value: String): String {
        val clean = value.replace(Regex("\\p{Cf}"), "").trim()
        val digits = clean.filter(Char::isDigit)
        return if (digits.length in 7..15 && Regex("^[+0-9 ().-]+$").matches(clean)) {
            digits
        } else {
            normalizeLabel(clean)
                .replace(Regex("\\s*\\((t[uú]|you)\\)", RegexOption.IGNORE_CASE), "")
                .trim()
        }
    }

    /**
     * Limpia y descompone texto a minúsculas sin acentos ni puntuación superflua.
     */
    fun normalizeLabel(value: String): String = value
        .replace(Regex("\\p{Cf}"), "")
        .trim()
        .lowercase()
        .replace('…', ' ')
        .replace("...", " ")
        .let { Normalizer.normalize(it, Normalizer.Form.NFD) }
        .replace(Regex("\\p{M}+"), "")
        .replace(Regex("[\\s:,;]+"), " ")
        .trim()
}
