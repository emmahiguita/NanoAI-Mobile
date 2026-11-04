package dev.nanoai.mobile.services.whatsapp

import android.graphics.Rect
import android.util.Log
import android.view.accessibility.AccessibilityNodeInfo
import dev.nanoai.mobile.services.AgentAccessibilityBridge

/**
 * QUÉ HACE: Localizador y ejecutor seguro del botón de envío en WhatsApp (MediaComposer y Chat).
 * CÓMO FUNCIONA: Dynamic-First (IDs conocidos -> descripción accesible -> click nativo con tap fallback).
 * POR QUÉ: Los botones en MediaComposerActivity a menudo requieren tap físico si ACTION_CLICK falla.
 * SOLID: Cumple SRP encapsulando exclusivamente la interacción con el control de envío (< 140 líneas).
 */
internal object WhatsAppSendActionHelper {
    private const val TAG = "nanoagent_verif"

    val SEND_RESOURCE_IDS = arrayOf(
        "com.whatsapp:id/send",
        "com.whatsapp.w4b:id/send",
        "com.whatsapp:id/caption_send_button",
        "com.whatsapp.w4b:id/caption_send_button",
        "com.whatsapp:id/send_button",
        "com.whatsapp.w4b:id/send_button",
        "com.whatsapp:id/media_composer_send",
        "com.whatsapp.w4b:id/media_composer_send"
    )

    fun hasMediaPreviewControls(root: AccessibilityNodeInfo): Boolean {
        for (id in SEND_RESOURCE_IDS) {
            val found = root.findAccessibilityNodeInfosByViewId(id).orEmpty()
            try {
                if (found.isNotEmpty()) {
                    Log.i(TAG, "verifyMediaPreview: encontrado control de envío por ID '$id'")
                    return true
                }
            } finally {
                found.forEach(AccessibilityNodeInfo::recycle)
            }
        }
        val hasLabel = hasSafeSendLabel(root)
        Log.i(TAG, "verifyMediaPreview: resultado hasSafeSendLabel=$hasLabel")
        return hasLabel
    }

    fun findAndClickSend(root: AccessibilityNodeInfo): Boolean {
        for (id in SEND_RESOURCE_IDS) {
            val nodes = root.findAccessibilityNodeInfosByViewId(id).orEmpty()
            try {
                for (sendNode in nodes) {
                    val bounds = Rect().also(sendNode::getBoundsInScreen)
                    Log.i(TAG, "Candidato envío por ID '$id': bounds=$bounds, clickable=${sendNode.isClickable}, enabled=${sendNode.isEnabled}")
                    if (clickWithTapFallback(sendNode)) {
                        Log.i(TAG, "Envío ejecutado exitosamente por Resource ID: $id")
                        return true
                    }
                }
            } finally {
                nodes.forEach(AccessibilityNodeInfo::recycle)
            }
        }

        val candidateTexts = listOf("Enviar", "Send")
        for (text in candidateTexts) {
            val nodes = root.findAccessibilityNodeInfosByText(text).orEmpty()
            try {
                for (node in nodes) {
                    val desc = node.contentDescription?.toString()
                    val nodeText = node.text?.toString()
                    val bounds = Rect().also(node::getBoundsInScreen)
                    Log.i(TAG, "Candidato envío por texto '$text': desc='$desc', text='$nodeText', bounds=$bounds")
                    if (isSafeSendLabelControl(root, node) && clickWithTapFallback(node)) {
                        Log.i(TAG, "Envío ejecutado exitosamente por etiqueta accesible: $text")
                        return true
                    }
                }
            } finally {
                nodes.forEach(AccessibilityNodeInfo::recycle)
            }
        }

        Log.w(TAG, "Fail-closed: no se encontró control de envío clickeable en la ventana")
        return false
    }

    fun clickWithTapFallback(node: AccessibilityNodeInfo?): Boolean {
        var current = node
        while (current != null) {
            if (current.isClickable && current.isEnabled && current.isVisibleToUser) {
                val clicked = current.performAction(AccessibilityNodeInfo.ACTION_CLICK)
                Log.i(TAG, "performAction(ACTION_CLICK) resultado: $clicked en clase ${current.className}")
                if (clicked) {
                    if (current !== node) current.recycle()
                    return true
                }
            }
            val parent = current.parent
            if (current !== node) current.recycle()
            current = parent
        }

        // Fallback robusto: si ACTION_CLICK fue consumido o bloqueado por Compose/ViewGroup,
        // ejecutamos un tap táctil físico mediante AccessibilityService.dispatchGesture
        if (node != null && node.isVisibleToUser) {
            val bounds = Rect().also(node::getBoundsInScreen)
            if (!bounds.isEmpty) {
                Log.i(TAG, "ACTION_CLICK falló; intentando fallback por tapAt(${bounds.centerX()}, ${bounds.centerY()})")
                val tapped = AgentAccessibilityBridge.service?.tapAt(bounds.centerX(), bounds.centerY()) ?: false
                Log.i(TAG, "tapAt resultado: $tapped")
                return tapped
            }
        }
        return false
    }

    fun hasSafeSendLabel(root: AccessibilityNodeInfo): Boolean {
        for (label in listOf("Enviar", "Send")) {
            val nodes = root.findAccessibilityNodeInfosByText(label).orEmpty()
            try {
                if (nodes.any { isSafeSendLabelControl(root, it) }) return true
            } finally {
                nodes.forEach(AccessibilityNodeInfo::recycle)
            }
        }
        return false
    }

    fun isSafeSendLabelControl(root: AccessibilityNodeInfo, node: AccessibilityNodeInfo): Boolean {
        val description = node.contentDescription?.toString()?.trim()?.lowercase().orEmpty()
        val text = node.text?.toString()?.trim()?.lowercase().orEmpty()
        val isSendLabel = description == "enviar" || description == "send" ||
            description.startsWith("enviar") || description.startsWith("send") ||
            text == "enviar" || text == "send"
        if (!isSendLabel) return false
        if (node.packageName?.toString() != root.packageName?.toString()) return false

        val rootBounds = Rect().also(root::getBoundsInScreen)
        val nodeBounds = Rect().also(node::getBoundsInScreen)
        if (rootBounds.height() <= 0 || nodeBounds.isEmpty) return false
        return nodeBounds.centerY() >= rootBounds.top + (rootBounds.height() * 0.50f)
    }
}
