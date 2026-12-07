package dev.nanoai.mobile.channels

import android.content.Intent
import android.os.Handler
import dev.nanoai.mobile.MainActivity
import dev.nanoai.mobile.services.AccessibilitySecurityGuard
import dev.nanoai.mobile.services.AccessibilityTreeDumper
import dev.nanoai.mobile.services.AgentAccessibilityBridge
import dev.nanoai.mobile.services.AgentAccessibilityService
import dev.nanoai.mobile.services.FlowScanOverlayHud
import dev.nanoai.mobile.services.FlowScanStepBuffer
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * QUÉ HACE: Atiende los métodos de Modo Escaneo QA (`startFlowScan`, `markFlowCheckpoint`, `getFlowScanStatus`, `stopFlowScan`).
 * CÓMO FUNCIONA: Valida el servicio de accesibilidad en el hilo principal, coordina [FlowScanStepBuffer] con
 *                [FlowScanOverlayHud] y lanza la app objetivo.
 * POR QUÉ EXISTE: Extiende `com.nanoai/agent` respetando SRP sin inflar `AgentChannelHandler.kt`.
 */
internal object AgentScanRequests {

    /** Devuelve `true` si [call] pertenece al grupo de escaneo de flujos QA. */
    fun handle(call: MethodCall, result: MethodChannel.Result, main: Handler): Boolean {
        when (call.method) {
            "startFlowScan" -> startFlowScan(call, result, main)
            "markFlowCheckpoint" -> markCheckpoint(result, main)
            "getFlowScanStatus" -> result.success(FlowScanStepBuffer.status(FlowScanOverlayHud.isShowing))
            "stopFlowScan" -> stopFlowScan(result)
            else -> return false
        }
        return true
    }

    private fun startFlowScan(call: MethodCall, result: MethodChannel.Result, main: Handler) {
        val targetPkg = call.argument<String>("targetPackage")?.trim().orEmpty()
        val showHud = call.argument<Boolean>("showHud") ?: true
        if (targetPkg.isEmpty() || targetPkg == "dev.nanoai.mobile") {
            result.error("INVALID_PKG", "Indica un paquete externo válido para escanear.", null)
            return
        }
        if (AccessibilitySecurityGuard.isExcludedPackage(targetPkg)) {
            result.error("EXCLUDED_PKG", "Paquete protegido por política de privacidad.", null)
            return
        }
        val service = AgentAccessibilityBridge.service
        if (service == null) {
            result.error("SERVICE_OFF", "AgentAccessibilityService no está conectado.", null)
            return
        }

        main.post {
            FlowScanStepBuffer.start(targetPkg) { count ->
                FlowScanOverlayHud.updateCount(count)
            }
            val hudShown = if (showHud) {
                FlowScanOverlayHud.show(
                    context = service,
                    onCheckpoint = { recordCheckpointOnService(service) },
                    onFinish = { finishFromHud(service) },
                )
            } else {
                FlowScanOverlayHud.dismiss()
                false
            }
            val launched = service.launchPackage(targetPkg)
            if (!launched) {
                FlowScanStepBuffer.abort()
                FlowScanOverlayHud.dismiss()
                result.error("LAUNCH_FAILED", "No se pudo abrir el paquete $targetPkg.", null)
                return@post
            }
            result.success(
                mapOf(
                    "started" to true,
                    "targetPackage" to targetPkg,
                    "hudVisible" to hudShown,
                ),
            )
        }
    }

    private fun markCheckpoint(result: MethodChannel.Result, main: Handler) {
        val service = AgentAccessibilityBridge.service
        if (service == null) {
            result.error("SERVICE_OFF", "AgentAccessibilityService no conectado.", null)
            return
        }
        main.post {
            val count = recordCheckpointOnService(service)
            result.success(mapOf("ok" to true, "stepCount" to count))
        }
    }

    private fun stopFlowScan(result: MethodChannel.Result) {
        FlowScanOverlayHud.dismiss()
        result.success(FlowScanStepBuffer.stopAndConsume())
    }

    private fun recordCheckpointOnService(service: AgentAccessibilityService): Int {
        val nodes = AccessibilityTreeDumper.dumpScreen(service)
        val pkg = nodes.firstOrNull()?.get("package")?.toString().orEmpty()
        val texts = nodes.mapNotNull { (it["text"] as? String)?.trim() }.filter { it.isNotEmpty() }
        return FlowScanStepBuffer.addManualCheckpoint(pkg, texts)
    }

    private fun finishFromHud(service: AgentAccessibilityService) {
        FlowScanStepBuffer.sealSession()
        FlowScanOverlayHud.dismiss()
        val reopen = Intent(service, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
        }
        runCatching { service.startActivity(reopen) }
    }
}
