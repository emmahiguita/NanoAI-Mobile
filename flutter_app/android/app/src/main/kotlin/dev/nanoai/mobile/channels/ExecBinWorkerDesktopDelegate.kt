package dev.nanoai.mobile.channels

import android.app.Activity
import android.os.Handler
import android.util.Log
import dev.nanoai.mobile.NativeRuntimeSupervisor
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Delegado de [ExecBinChannelHandler] para workers nativos, paquetes,
 * escritorio gráfico (VNC/XServer) y permisos de almacenamiento.
 *
 * Se conecta con [NativeRuntimeSupervisor] en [ioScope] para evitar bloqueos
 * en el hilo principal durante conexiones `:nanoshell` o arranques X11, y
 * reutiliza [ExecBinProbeDelegate.postResult] para responder a Flutter.
 */
internal class ExecBinWorkerDesktopDelegate(
    private val activity: Activity,
    private val ioScope: CoroutineScope,
    private val mainHandler: Handler,
    private val nativeSupervisor: NativeRuntimeSupervisor,
    private val probeDelegate: ExecBinProbeDelegate,
    private val onRequestStoragePermission: ((MethodChannel.Result) -> Unit)? = null,
) {
    companion object {
        private const val DESKTOP_START_TIMEOUT_MS = 60_000L
        private const val TAG = "ExecBinChannel"
    }

    /** Lanza un comando en el worker nativo fuera del hilo principal. */
    fun handleWorkerSpawn(call: MethodCall, result: MethodChannel.Result) {
        val spec = call.arguments as? Map<*, *>
        val binaryPath = spec?.get("binaryPath") as? String
        val argv = (spec?.get("argv") as? List<*>)?.map { it.toString() } ?: emptyList()
        val envMap = (spec?.get("envp") as? Map<*, *>) ?: emptyMap<Any?, Any?>()
        val envp = envMap.map { "${it.key}=${it.value}" }
        val ldPreload = spec?.get("ldPreload") as? String

        if (binaryPath == null) {
            result.error("bad_args", "binaryPath requerido", null)
            return
        }

        // spawnWorker() puede esperar la conexión :nanoshell; corre en IO para no congelar la UI.
        ioScope.launch {
            try {
                val taskId = withContext(Dispatchers.IO) {
                    nativeSupervisor.spawnWorker(binaryPath, argv, envp, ldPreload)
                }
                probeDelegate.postResult(result) {
                    if (taskId != null) {
                        it.success(mapOf("taskId" to taskId))
                    } else {
                        it.error("worker_unavailable", "worker no disponible", null)
                    }
                }
            } catch (e: IllegalArgumentException) {
                probeDelegate.postResult(result) { it.error("bad_path", e.message, null) }
            }
        }
    }

    /** Detiene el proceso worker completo si está conectado. */
    fun handleWorkerKill(result: MethodChannel.Result) {
        if (nativeSupervisor.killWorker()) result.success(true)
        else result.error("worker_kill_failed", "worker no conectado", null)
    }

    /** Cancela una tarea puntual dentro del worker por su identificador. */
    fun handleWorkerKillTask(call: MethodCall, result: MethodChannel.Result) {
        val taskId = call.arguments as? String
        if (taskId == null) {
            result.error("bad_args", "taskId requerido", null)
            return
        }
        ioScope.launch {
            val ok = withContext(Dispatchers.IO) {
                nativeSupervisor.killWorkerTask(taskId)
            }
            probeDelegate.postResult(result) { it.success(ok) }
        }
    }

    /** Instala paquetes solicitados por Flutter reportando progreso en logs. */
    fun handleInstallPackages(call: MethodCall, result: MethodChannel.Result) {
        val spec = call.arguments as? Map<*, *>
        val pkgs = (spec?.get("packages") as? List<*>)?.map { it.toString() } ?: emptyList()

        if (pkgs.isEmpty()) {
            result.error("bad_args", "packages requerido", null)
            return
        }

        ioScope.launch {
            val ok = nativeSupervisor.installPackages(pkgs) { stage, pct ->
                Log.i(TAG, "install $stage $pct%")
            }
            probeDelegate.postResult(result) {
                if (ok) it.success(mapOf("installed" to true))
                else it.error("install_failed", "fallo instalando ${pkgs.joinToString(", ")}", null)
            }
        }
    }

    /** Instala los componentes del entorno gráfico de escritorio. */
    fun handleInstallGraphical(result: MethodChannel.Result) {
        ioScope.launch {
            val ok = nativeSupervisor.installGraphical { stage, pct ->
                Log.i(TAG, "graphical $stage $pct%")
            }
            probeDelegate.postResult(result) {
                if (ok) it.success(mapOf("installed" to true))
                else it.error("install_failed", "fallo instalando escritorio", null)
            }
        }
    }

    /**
     * Inicia el escritorio virtual con geometría opcional y guarda un timeout de 60s
     * mediante [AtomicBoolean] para evitar doble respuesta entre hilos.
     */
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

    /** Reenvía la solicitud de permisos compartidos al callback de MainActivity. */
    fun handleRequestStoragePermission(result: MethodChannel.Result) {
        val callback = onRequestStoragePermission
        if (callback == null) {
            result.error("unavailable", "requestStoragePermission no registrado", null)
            return
        }
        callback(result)
    }

    /** Detiene el escritorio gráfico y notifica al finalizar. */
    fun handleStopDesktop(result: MethodChannel.Result) {
        ioScope.launch {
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
        ioScope.launch {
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
}
