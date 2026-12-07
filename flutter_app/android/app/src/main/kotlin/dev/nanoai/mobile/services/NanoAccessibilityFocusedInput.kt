// NanoAccessibilityFocusedInput.kt — Escritura sobre el cursor IME o nodo enfocado sin ID.
//
// QUÉ HACE:
// Inserta texto en el campo actualmente enfocado cuando no existe resourceId ni bounds
// explícitos (por ejemplo, inputs de WebView o Flutter/híbridos).
//
// CÓMO FUNCIONA:
// 1) Intenta commitText directo vía Accessibility InputMethod (Android 13+).
// 2) Busca el nodo FOCUS_INPUT visible y no-contraseña que soporte SET_TEXT o PASTE.
// 3) Si usa ACTION_PASTE, respalda y restaura el portapapeles previo del usuario.
//
// POR QUÉ EXISTE:
// Mantiene NanoAccessibilityInput.kt debajo de 200 líneas (SRP) y soporta editores híbridos.
package dev.nanoai.mobile.services

import android.accessibilityservice.AccessibilityService
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.os.Bundle
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo

internal object NanoAccessibilityFocusedInput {
    /** Escribe directo en el cursor IME activo o nodo enfocado (SET_TEXT / PASTE). */
    fun write(service: AccessibilityService, text: String): Boolean {
        when (NanoAccessibleInputConnection.writeFocused(service, text)) {
            NanoAccessibleInputConnection.Result.DISPATCHED -> return true
            NanoAccessibleInputConnection.Result.UNCERTAIN -> return false
            NanoAccessibleInputConnection.Result.UNAVAILABLE -> Unit
        }
        val focused = findFocusedNodeAcrossWindows(service) ?: return false
        return try {
            val canSetText = focused.actionList.any { it.id == AccessibilityNodeInfo.ACTION_SET_TEXT }
            val canPaste = focused.actionList.any { it.id == AccessibilityNodeInfo.ACTION_PASTE }
            if (canSetText) {
                val next = if (NanoAccessibilityText.isEmptyEditor(focused) || focused.text.isNullOrBlank()) {
                    text
                } else {
                    "${focused.text} $text"
                }
                focused.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, Bundle().apply {
                    putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, next)
                })
            } else if (canPaste) {
                pasteIntoNode(service, focused, text)
            } else {
                false
            }
        } finally {
            focused.recycle()
        }
    }

    /** Pega texto vía ClipboardManager restaurando el portapapeles previo del usuario. */
    private fun pasteIntoNode(
        service: AccessibilityService,
        node: AccessibilityNodeInfo,
        text: String,
    ): Boolean {
        val cm = service.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager ?: return false
        val previous = cm.primaryClip
        cm.setPrimaryClip(ClipData.newPlainText("nano_qa", text))
        return try {
            node.performAction(AccessibilityNodeInfo.ACTION_PASTE)
        } finally {
            if (previous != null) cm.setPrimaryClip(previous)
        }
    }

    private fun findFocusedNodeAcrossWindows(service: AccessibilityService): AccessibilityNodeInfo? {
        for (window in service.windows.orEmpty()) {
            if (window.type != AccessibilityWindowInfo.TYPE_APPLICATION) continue
            val root = window.root ?: continue
            val hit = try { root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT) } finally { root.recycle() }
            if (hit != null) {
                val acceptsInput = hit.isEditable ||
                    hit.actionList.any {
                        it.id == AccessibilityNodeInfo.ACTION_SET_TEXT ||
                            it.id == AccessibilityNodeInfo.ACTION_PASTE
                    }
                if (acceptsInput && hit.isEnabled && hit.isVisibleToUser && !hit.isPassword) return hit
                hit.recycle()
            }
        }
        return null
    }
}
