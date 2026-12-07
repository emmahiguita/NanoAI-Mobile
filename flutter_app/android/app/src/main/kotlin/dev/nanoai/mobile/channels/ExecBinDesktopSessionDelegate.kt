package dev.nanoai.mobile.channels

import android.app.Activity
import android.os.Handler
import android.util.Log
import dev.nanoai.mobile.NativeRuntimeSupervisor
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch
import java.util.concurrent.atomic.AtomicBoolean

/**
 * QUÉ HACE: Gestiona ciclo de vida y lanzamiento de apps en el escritorio gráfico Android (VNC/X11).
 * CÓMO FUNCIONA: Encapsula arranque con timeout de 60s vía [AtomicBoolean], detención protegida en
 * [ioScope], lanzamiento de aplicaciones X11 y consulta de estado hacia Flutter en el hilo de UI.
 * POR QUÉ EXISTE: Separa el ciclo de escritorio del puente worker/paquetes en
 * [ExecBinWorkerDesktopDelegate] para mantener ambos módulos < 200 líneas y con responsabilidad única.
 */
internal class ExecBinDesktopSessionDelegate(
    private val activity: Activity,
    private val ioScope: CoroutineScope,
    private val mainHandler: Handler,
    private val nativeSupervisor: NativeRuntimeSupervisor,
    private val probeDelegate: ExecBinProbeDelegate,
) {
    private companion object {
        const val DESKTOP_START_TIMEOUT_MS = 60_000L
        const val TAG = "ExecBinChannel"
    }

    /** Inicia el escritorio virtual con geometría opcional y timeout de 60s. */
    fun handleStartDesktop(call: MethodCall, result: MethodChannel.Result) {
        val vncPassword = call.argument<String>("vncPassword") ?: ""
        val width = call.argument<Int>("width") ?: 0
        val height = call.argument<Int>("height") ?: 0
        val done = AtomicBoolean(false)
        val timeoutRunnable = Runnable {
            if (done.compareAndSet(false, true)) {
                result.error("desktop_timeout", "Timeout esperando inicio de desktop (60s)", null)
            }
        }
        mainHandler.postDelayed(timeoutRunnable, DESKTOP_START_TIMEOUT_MS)

        nativeSupervisor.startDesktop(
            vncPassword = vncPassword,
            width = width,
            height = height,
            onStatus = { status -> Log.i(TAG, status) },
            onReady = {
                if (done.compareAndSet(false, true)) {
                    mainHandler.removeCallbacks(timeoutRunnable)
                    activity.runOnUiThread { result.success(true) }
                }
            },
            onError = { msg ->
                if (done.compareAndSet(false, true)) {
                    mainHandler.removeCallbacks(timeoutRunnable)
                    activity.runOnUiThread { result.error("desktop_failed", msg, null) }
                }
            },
        )
    }

    /** Detiene el escritorio gráfico y responde al finalizar en IO. */
    fun handleStopDesktop(result: MethodChannel.Result) {
        launchGuarded(ioScope, probeDelegate, result, "stop_error") {
            nativeSupervisor.stopDesktop()
            probeDelegate.postResult(result) { it.success(true) }
        }
    }

    /** Lanza una aplicación X11 dentro de la sesión de escritorio activa. */
    fun handleLaunchApp(call: MethodCall, result: MethodChannel.Result) {
        val app = (call.arguments as? Map<*, *>)?.get("app") as? String
        if (app == null) {
            result.error("bad_args", "app requerido", null)
            return
        }
        launchGuarded(ioScope, probeDelegate, result, "launch_error") {
            val ok = nativeSupervisor.launchApp(app)
            probeDelegate.postResult(result) { it.success(ok) }
        }
    }

    /** Consulta el estado actual del escritorio gráfico en el hilo de UI. */
    fun handleGetDesktopStatus(result: MethodChannel.Result) {
        nativeSupervisor.getDesktopStatus { status ->
            activity.runOnUiThread { result.success(status) }
        }
    }

    internal fun launchGuarded(
        scope: CoroutineScope,
        probe: ExecBinProbeDelegate,
        result: MethodChannel.Result,
        errorCode: String,
        block: suspend () -> Unit,
    ) {
        scope.launch {
            try {
                block()
            } catch (e: Exception) {
                probe.postResult(result) { it.error(errorCode, e.message ?: "Error", null) }
            }
        }
    }
}
