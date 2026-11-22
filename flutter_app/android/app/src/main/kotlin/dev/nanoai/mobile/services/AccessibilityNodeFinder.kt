package dev.nanoai.mobile.services

import android.accessibilityservice.AccessibilityService
import android.view.accessibility.AccessibilityNodeInfo

/**
 * Búsqueda de nodos en la ventana activa por texto o `contentDescription`.
 *
 * Responsabilidad única (SRP): recorrer el árbol en profundidad reciclando
 * estrictamente cada nodo intermedio y los remanentes de la pila al cortar.
 */
internal object AccessibilityNodeFinder {

    /** Busca nodos cuyo `text` o `contentDescription` contenga [query] (case-insensitive). */
    fun findText(
        service: AccessibilityService,
        query: String,
        maxResults: Int,
    ): List<Map<String, Any?>> {
        val root = service.rootInActiveWindow ?: return emptyList()
        val q = query.lowercase()
        val hits = mutableListOf<Map<String, Any?>>()
        val stack = ArrayDeque<AccessibilityNodeInfo>()
        stack.add(root)
        while (stack.isNotEmpty() && hits.size < maxResults) {
            val node = stack.removeLast()
            val text = node.text?.toString()?.lowercase() ?: ""
            val desc = node.contentDescription?.toString()?.lowercase() ?: ""
            if (text.contains(q) || desc.contains(q)) {
                hits.add(NanoAccessibilityNodeSnapshot.toMap(node))
            }
            for (i in 0 until node.childCount) {
                node.getChild(i)?.let(stack::add)
            }
            if (node !== root) node.recycle()
        }
        while (stack.isNotEmpty()) {
            val leftover = stack.removeLast()
            if (leftover !== root) leftover.recycle()
        }
        root.recycle()
        return hits
    }

    /** Encuentra el primer nodo clickable que coincida con [text]; recicla los descartados. */
    fun findFirstClickableByText(
        service: AccessibilityService,
        text: String,
    ): AccessibilityNodeInfo? {
        val root = service.rootInActiveWindow ?: return null
        val q = text.lowercase()
        var found: AccessibilityNodeInfo? = null
        val stack = ArrayDeque<AccessibilityNodeInfo>()
        stack.add(root)
        while (stack.isNotEmpty()) {
            val node = stack.removeLast()
            val t = node.text?.toString()?.lowercase() ?: ""
            val d = node.contentDescription?.toString()?.lowercase() ?: ""
            if ((t.contains(q) || d.contains(q)) && node.isClickable) {
                found = node
                break
            }
            for (i in 0 until node.childCount) {
                node.getChild(i)?.let(stack::add)
            }
            if (node !== root) node.recycle()
        }
        while (stack.isNotEmpty()) {
            val leftover = stack.removeLast()
            if (leftover !== root && leftover !== found) leftover.recycle()
        }
        if (found !== root) root.recycle()
        return found
    }
}
