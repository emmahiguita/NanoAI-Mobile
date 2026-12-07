package dev.nanoai.mobile.services

import android.accessibilityservice.AccessibilityService
import android.graphics.Rect
import android.os.Bundle
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo
import dev.nanoai.mobile.input.NanoKeyboardAutomation

/** Escribe en un único editor actual; el teclado o un overlay no eligen la ventana. */
internal object NanoAccessibilityInput {
    /** Revalida el editor enfocado y protege el borrador antes de cada estrategia.
     * Prioriza la conexión accesible verificable; no repite tras resultado incierto.
     * La aceptación solo inicia la comprobación del texto, nunca acredita envío. */
    fun write(service: AccessibilityService, text: String, id: String, bounds: IntArray): Boolean {
        if (id.isBlank() && bounds.size == 4 && bounds.all { it == 0 }) {
            return NanoAccessibilityFocusedInput.write(service, text)
        }
        val root = targetRoot(service, id) ?: return false
        val node = try { findEditor(root, id, bounds) } finally { root.recycle() }
            ?: return false
        return try {
            if (!node.refresh() || !matches(node, id, bounds)) return false
            val pkg = node.packageName?.toString().orEmpty()
            val isNonEmptyWa = pkg in setOf("com.whatsapp", "com.whatsapp.w4b") &&
                node.viewIdResourceName == "$pkg:id/entry" &&
                !NanoAccessibilityText.isEmptyEditor(node)
            if (!isNonEmptyWa) {
                when (NanoAccessibleInputConnection.write(service, node, text)) {
                    NanoAccessibleInputConnection.Result.DISPATCHED -> return true
                    NanoAccessibleInputConnection.Result.UNCERTAIN -> return false
                    NanoAccessibleInputConnection.Result.UNAVAILABLE -> Unit
                }
            }
            if (!node.refresh() || !matches(node, id, bounds)) return false
            if (isNonEmptyWa) {
                val append = if (text.startsWith(" ")) text else " $text"
                return NanoAccessibleInputConnection.writeFocused(service, append) ==
                    NanoAccessibleInputConnection.Result.DISPATCHED
            }
            if (!node.actionList.any { it.id == AccessibilityNodeInfo.ACTION_SET_TEXT }) {
                val previous = if (NanoAccessibilityText.isEmptyEditor(node)) "" else
                    node.text?.toString() ?: return false
                return NanoKeyboardAutomation.replace(pkg, id, previous, text) {
                    node.refresh() && matches(node, id, bounds) &&
                        uniqueImeEditor(service, pkg, id)
                }
            }
            val ok = node.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, Bundle().apply {
                putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, text)
            })
            if (ok) true
            else NanoAccessibleInputConnection.writeFocused(service, text) ==
                NanoAccessibleInputConnection.Result.DISPATCHED
        } finally { node.recycle() }
    }

    /** Descarta ids de editores repetidos, incluso si solo uno tiene foco. */
    private fun uniqueImeEditor(service: AccessibilityService, pkg: String, id: String): Boolean {
        if (!id.startsWith("$pkg:id/")) return false
        var count = 0
        for (window in service.windows.orEmpty()) {
            if (window.type != AccessibilityWindowInfo.TYPE_APPLICATION) continue
            val root = window.root ?: continue
            try {
                if (root.packageName?.toString() != pkg) continue
                val matches = root.findAccessibilityNodeInfosByViewId(id)
                try {
                    count += matches.count { it.isEditable }
                } finally {
                    matches.forEach { it.recycle() }
                }
                if (count > 1) return false
            } finally {
                root.recycle()
            }
        }
        return count == 1
    }

    /** Prioriza ventanas de aplicación (ignora IME/overlays) y campos enfocados sin ID. */
    private fun targetRoot(service: AccessibilityService, id: String): AccessibilityNodeInfo? {
        val pkg = id.substringBefore(":id/", "")
        val active = service.rootInActiveWindow
        val isAppWin = active?.window?.type == AccessibilityWindowInfo.TYPE_APPLICATION
        if (active != null && isAppWin && (pkg.isEmpty() || active.packageName?.toString() == pkg)) {
            return active
        }
        active?.recycle()
        var match: AccessibilityNodeInfo? = null
        for (window in service.windows.orEmpty()) {
            if (window.type != AccessibilityWindowInfo.TYPE_APPLICATION) continue
            val root = window.root ?: continue
            if (pkg.isNotEmpty()) {
                if ((!window.isActive && !window.isFocused) || root.packageName?.toString() != pkg) {
                    root.recycle(); continue
                }
            } else {
                val f = root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT)
                val hasFocus = f != null
                f?.recycle()
                if (!hasFocus && !window.isActive && !window.isFocused) { root.recycle(); continue }
            }
            if (match != null) { root.recycle(); match.recycle(); return null }
            match = root
        }
        return match
    }

    /** Busca primero en foco O(1); luego recorrido acotado sin descartar hallazgo único. */
    private fun findEditor(root: AccessibilityNodeInfo, id: String, bounds: IntArray): AccessibilityNodeInfo? {
        root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT)?.let { focused ->
            if (matches(focused, id, bounds)) return focused
            focused.recycle()
        }
        var found: AccessibilityNodeInfo? = null
        val pending = ArrayDeque<AccessibilityNodeInfo>()
        for (i in 0 until root.childCount) root.getChild(i)?.let(pending::addLast)
        if (matches(root, id, bounds)) {
            pending.forEach { it.recycle() }
            return null
        }
        var count = 0
        try {
            while (pending.isNotEmpty() && count++ < 2000) {
                val node = pending.removeLast()
                if (matches(node, id, bounds)) {
                    if (found != null) { node.recycle(); found.recycle(); return null }
                    found = node
                } else {
                    for (i in 0 until node.childCount) node.getChild(i)?.let(pending::addLast)
                    node.recycle()
                }
            }
            return found
        } finally { pending.forEach { it.recycle() } }
    }

    /** Usa la misma tolerancia de ocho píxeles del contrato existente, sin buscar por posición sola. */
    private fun matches(node: AccessibilityNodeInfo, id: String, expected: IntArray): Boolean {
        if (expected.size != 4 || !node.isEditable || !node.isFocused ||
            !node.isEnabled || !node.isVisibleToUser || node.isPassword ||
            (id.isNotBlank() && node.viewIdResourceName != id)) return false
        val actual = Rect().also(node::getBoundsInScreen)
        return kotlin.math.abs(actual.left - expected[0]) <= 8 &&
            kotlin.math.abs(actual.top - expected[1]) <= 8 &&
            kotlin.math.abs(actual.right - expected[2]) <= 8 &&
            kotlin.math.abs(actual.bottom - expected[3]) <= 8
    }
}
