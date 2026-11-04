package dev.nanoai.mobile.services.whatsapp

import android.util.Log
import android.view.accessibility.AccessibilityNodeInfo

/**
 * QUÉ HACE: Verificador atómico de identidad y orquestador de envío multimedia en WhatsApp.
 * CÓMO FUNCIONA: Implementa Dynamic-First (cabecera conversación -> chips de preview -> delegación de envío).
 * POR QUÉ: Garantiza honestidad fail-closed sin bloqueos fantasma en videos, fotos y documentos (< 130 líneas).
 * SOLID: SRP separando validación de identidad y delegando acción táctil a [WhatsAppSendActionHelper].
 */
object WhatsAppMediaVerifier {
    private const val TAG = "nanoagent_verif"

    private val HEADER_RESOURCE_IDS = arrayOf(
        "com.whatsapp:id/conversation_contact_name",
        "com.whatsapp.w4b:id/conversation_contact_name",
        "com.whatsapp:id/conversation_contact",
        "com.whatsapp.w4b:id/conversation_contact"
    )

    /**
     * QUÉ HACE: Verifica que el destinatario coincida con el contacto solicitado.
     * CÓMO FUNCIONA: Revisa cabecera de chat o chips y etiquetas de vista previa multimedia.
     */
    fun verifyRecipient(root: AccessibilityNodeInfo, targetContact: String?, expectedAlias: String? = null): Boolean {
        if (targetContact.isNullOrBlank() && expectedAlias.isNullOrBlank()) {
            Log.w(TAG, "verifyRecipient bloqueado: targetContact y expectedAlias están vacíos")
            return false
        }

        val candidates = listOfNotNull(targetContact, expectedAlias)
            .flatMap { it.split(",") }
            .map(String::trim)
            .filter(String::isNotEmpty)
            .map(::normalizeIdentity)
            .distinct()

        Log.i(TAG, "verifyRecipient iniciando con candidatos: $candidates (rootClass=${root.className})")

        for (resourceId in HEADER_RESOURCE_IDS) {
            val nodes = root.findAccessibilityNodeInfosByViewId(resourceId).orEmpty()
            try {
                for (node in nodes) {
                    val rawText = node.text?.toString()
                    val rawDesc = node.contentDescription?.toString()
                    val normText = rawText?.let(::normalizeIdentity)
                    val normDesc = rawDesc?.let(::normalizeIdentity)
                    Log.i(TAG, "Encabezado evaluado ($resourceId): text='$rawText' ($normText), desc='$rawDesc' ($normDesc)")
                    if (candidates.contains(normText) || candidates.contains(normDesc)) {
                        Log.i(TAG, "Destinatario confirmado en el encabezado de WhatsApp")
                        return true
                    }
                }
            } finally {
                nodes.forEach(AccessibilityNodeInfo::recycle)
            }
        }

        // Vista previa multimedia (MediaComposerActivity / DocumentPreviewActivity)
        val previewMatch = WhatsAppDocumentPreview.matchesRecipient(root, listOfNotNull(targetContact, expectedAlias))
        if (previewMatch) {
            Log.i(TAG, "Destinatario confirmado en la vista previa multimedia de WhatsApp")
            return true
        }

        Log.w(TAG, "Fail-closed: ni el encabezado ni la vista previa confirmaron a: $candidates")
        return false
    }

    fun normalizeIdentity(value: String): String {
        val trimmed = value.trim()
        val digits = trimmed.filter(Char::isDigit)
        return if (digits.length in 7..15 && Regex("^[+0-9 ().-]+$").matches(trimmed)) {
            digits
        } else {
            trimmed.lowercase().replace(Regex("\\s+"), " ")
        }
    }

    /**
     * Confirma si la vista previa multimedia está activa mediante presencia de controles.
     */
    fun verifyMediaPreview(root: AccessibilityNodeInfo): Boolean =
        WhatsAppSendActionHelper.hasMediaPreviewControls(root)

    /**
     * Localiza y ejecuta la acción sobre el botón de envío en WhatsApp.
     */
    fun findAndClickSendButton(root: AccessibilityNodeInfo): Boolean =
        WhatsAppSendActionHelper.findAndClickSend(root)
}
