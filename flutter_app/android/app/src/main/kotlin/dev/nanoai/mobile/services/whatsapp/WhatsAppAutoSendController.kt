package dev.nanoai.mobile.services.whatsapp

import android.accessibilityservice.AccessibilityService
import android.util.Log

/**
 * QUÉ HACE: Controlador del ciclo de auto-envío y retorno automático para Accesibilidad en WhatsApp.
 * CÓMO FUNCIONA: Encuentra la ventana interactuable de WhatsApp, verifica los elementos y pulsa el botón
 *                de envío. Tras enviar exitosamente, ejecuta un retorno automático a la UI de Nano.
 * POR QUÉ: Mantiene la experiencia de usuario dentro de Nano AI ("Nano sigue presente"), evitando que
 *          el usuario quede atascado en WhatsApp tras compartir un archivo multimedia.
 * SOLID: Cumple SRP (Responsabilidad Única en la automatización del flujo de retorno) (< 160 líneas).
 */
object WhatsAppAutoSendController {
    private const val TAG = "nanoagent_autosend"

    private var sessionKey: String = ""
    private var pickerSessionDetected = false
    private var pickerRecipientSelected = false
    private var pickerAdvanceClicked = false

    fun resetSession() {
        WhatsAppUsernameVerifier.reset()
        WhatsAppSharePickerController.resetSession()
        sessionKey = ""
        pickerSessionDetected = false
        pickerRecipientSelected = false
        pickerAdvanceClicked = false
    }

    /**
     * QUÉ HACE: Intenta encontrar el botón de envío en la ventana interactuable y retornar a Nano.
     */
    fun performAutoSendAndReturn(
        service: AccessibilityService,
        targetPkg: String? = null,
        targetContact: String? = null,
        expectedAlias: String? = null,
        expectedText: String? = null,
        documentName: String? = null,
        returnToNano: Boolean = true,
    ): Boolean {
        if (dev.nanoai.mobile.BuildConfig.PLAY_STORE_BUILD) {
            Log.i(TAG, "Auto-send deshabilitado en build de Google Play para cumplir la política de Accesibilidad")
            return false
        }
        val rootNode = InteractiveWindowFinder.findTargetRootNode(service, targetPkg)
        if (rootNode == null) {
            Log.d(TAG, "Ventana de WhatsApp no lista o no visible aún")
            return false
        }
        try {
            val currentKey = listOf(targetPkg, targetContact, expectedAlias).joinToString("|")
            if (sessionKey != currentKey) {
                resetSession()
                sessionKey = currentKey
            }

            if (targetContact.isNullOrBlank() && expectedAlias.isNullOrBlank()) {
                Log.w(TAG, "Autoenvío bloqueado: falta identidad explícita del destinatario")
                return false
            }
            val lastWhatsAppEvent = dev.nanoai.mobile.services.AgentAccessibilityBridge.lastEvent
                ?.takeIf { event ->
                    targetPkg.isNullOrBlank() || event.packageName.equals(targetPkg, ignoreCase = true)
                }
            val pickerWindow = WhatsAppSharePickerController.isPicker(
                rootNode,
                lastWhatsAppEvent?.className,
            )

            Log.i(TAG, "Tick auto-send: rootClass=${rootNode.className}, contact='$targetContact', alias='$expectedAlias', picker=$pickerWindow, advanceClicked=$pickerAdvanceClicked")

            if (pickerWindow) pickerSessionDetected = true
            if (pickerSessionDetected && !pickerAdvanceClicked) {
                if (!pickerRecipientSelected) {
                    when (
                        WhatsAppSharePickerController.prepareRecipient(
                            rootNode,
                            targetContact,
                            expectedAlias,
                            pickerPreviouslyDetected = true,
                        )
                    ) {
                        SharePickerProgress.RECIPIENT_SELECTED -> pickerRecipientSelected = true
                        SharePickerProgress.AMBIGUOUS -> Log.w(
                            TAG,
                            "Autoenvío bloqueado: el selector contiene destinatarios ambiguos",
                        )
                        else -> Unit
                    }
                }
                if (pickerRecipientSelected && !pickerAdvanceClicked && WhatsAppSharePickerController.clickAdvance(rootNode)) {
                    pickerAdvanceClicked = true
                    pickerSessionDetected = false
                    if (expectedText != null) {
                        Log.i(TAG, "Texto enviado desde selector de WhatsApp; programando retorno a Nano")
                        scheduleReturnToNano(service)
                        return true
                    }
                }
                return false
            }
            if (pickerWindow) return false

            val recipientOk = when {
                targetContact?.startsWith("@") == true -> {
                    val alias = WhatsAppUsernameVerifier.prepare(rootNode, service, targetContact) ?: return false
                    WhatsAppMediaVerifier.verifyRecipient(rootNode, null, alias)
                }
                pickerAdvanceClicked && expectedText == null && WhatsAppMediaVerifier.verifyMediaPreview(rootNode) -> {
                    Log.i(TAG, "Destinatario previamente validado en selector para preview de medios")
                    true
                }
                else -> WhatsAppMediaVerifier.verifyRecipient(rootNode, targetContact, expectedAlias)
            }
            if (!recipientOk) {
                Log.w(TAG, "Destinatario aún no coincide en la UI de WhatsApp (contact='$targetContact', alias='$expectedAlias')")
                return false
            }

            if (expectedText != null && !WhatsAppDraftVerifier.matches(rootNode, expectedText)) {
                Log.w(TAG, "Borrador de texto no coincide con expectedText")
                return false
            }

            if (documentName != null && !WhatsAppDocumentPreview.matchesFile(rootNode, documentName)) {
                Log.w(TAG, "Documento no coincide con expectedName: $documentName")
                return false
            }

            val clicked = WhatsAppMediaVerifier.findAndClickSendButton(rootNode)
            if (!clicked) {
                Log.w(TAG, "Botón de envío no encontrado o no clickeable en este tick")
                return false
            }

            Log.i(TAG, "Acción de envío pulsada exitosamente; programando retorno")

            if (returnToNano) {
                scheduleReturnToNano(service)
            } else {
                WhatsAppSendProgress.finishReturn(true)
            }
            return true
        } finally {
            rootNode.recycle()
        }
    }

    private fun scheduleReturnToNano(service: AccessibilityService) =
        WhatsAppReturnController.schedule(service)
}
