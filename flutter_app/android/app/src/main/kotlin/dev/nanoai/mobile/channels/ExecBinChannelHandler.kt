package dev.nanoai.mobile.channels

import android.app.Activity
import android.os.Handler
import dev.nanoai.mobile.DownloadService
import dev.nanoai.mobile.NativeRuntimeSupervisor
import dev.nanoai.mobile.SecurePathPolicy
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import java.io.File

/**
 * Handler dedicado para el canal `com.nanoai/exec_bin`.
 *
 * Actúa como fachada del MethodChannel delegando cada grupo de operaciones
 * en [ExecBinProbeDelegate], [ExecBinWorkerDesktopDelegate] y
 * [ExecBinBootstrapDelegate] para mantener responsabilidades separadas y
 * evitar bloquear el hilo principal.
 */
class ExecBinChannelHandler(
    activity: Activity,
    filesDir: File,
    pathPolicy: SecurePathPolicy,
    downloadService: DownloadService,
    ioScope: CoroutineScope,
    mainHandler: Handler,
    nativeSupervisor: NativeRuntimeSupervisor,
    onRequestStoragePermission: ((MethodChannel.Result) -> Unit)? = null,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.nanoai/exec_bin"
    }

    private val probeDelegate = ExecBinProbeDelegate(
        filesDir = filesDir,
        nativeLibDir = File(activity.applicationInfo.nativeLibraryDir),
        pathPolicy = pathPolicy,
        ioScope = ioScope,
        mainHandler = mainHandler,
    )

    private val workerDesktopDelegate = ExecBinWorkerDesktopDelegate(
        activity = activity,
        ioScope = ioScope,
        mainHandler = mainHandler,
        nativeSupervisor = nativeSupervisor,
        probeDelegate = probeDelegate,
        onRequestStoragePermission = onRequestStoragePermission,
    )

    private val bootstrapDelegate = ExecBinBootstrapDelegate(
        filesDir = filesDir,
        pathPolicy = pathPolicy,
        downloadService = downloadService,
        ioScope = ioScope,
        probeDelegate = probeDelegate,
    )

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "makeExecutable" -> probeDelegate.handleMakeExecutable(call, result)
            "getFilesDir" -> probeDelegate.handleGetFilesDir(result)
            "getNativeLibDir" -> probeDelegate.handleGetNativeLibDir(result)
            "probeExec" -> probeDelegate.handleProbeExec(call, result)
            "workerSpawn" -> workerDesktopDelegate.handleWorkerSpawn(call, result)
            "workerKill" -> workerDesktopDelegate.handleWorkerKill(result)
            "workerKillTask" -> workerDesktopDelegate.handleWorkerKillTask(call, result)
            "installPackages" -> workerDesktopDelegate.handleInstallPackages(call, result)
            "installGraphical" -> workerDesktopDelegate.handleInstallGraphical(result)
            "startDesktop" -> workerDesktopDelegate.handleStartDesktop(call, result)
            "stopDesktop" -> workerDesktopDelegate.handleStopDesktop(result)
            "launchApp" -> workerDesktopDelegate.handleLaunchApp(call, result)
            "getDesktopStatus" -> workerDesktopDelegate.handleGetDesktopStatus(result)
            "requestStoragePermission" -> workerDesktopDelegate.handleRequestStoragePermission(result)
            "downloadBootstrap" -> bootstrapDelegate.handleDownloadBootstrap(call, result)
            "extractBootstrap" -> bootstrapDelegate.handleExtractBootstrap(call, result)
            "isBootstrapInstalled" -> bootstrapDelegate.handleIsBootstrapInstalled(call, result)
            "downloadFile" -> bootstrapDelegate.handleDownloadFile(call, result)
            else -> result.notImplemented()
        }
    }
}
