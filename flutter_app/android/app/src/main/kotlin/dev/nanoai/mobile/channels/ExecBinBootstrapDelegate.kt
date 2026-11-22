package dev.nanoai.mobile.channels

import android.util.Log
import dev.nanoai.mobile.DownloadService
import dev.nanoai.mobile.SecurePathPolicy
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch
import java.io.File

/**
 * Delegado de [ExecBinChannelHandler] para descarga, extracción y
 * verificación de instalación del bootstrap de Nano y archivos auxiliares.
 *
 * Se conecta con [DownloadService], [SecurePathPolicy] y [ExecBinBootstrapArchive],
 * reutilizando [ExecBinProbeDelegate.postResult] para responder sin bloquear UI.
 */
internal class ExecBinBootstrapDelegate(
    private val filesDir: File,
    private val pathPolicy: SecurePathPolicy,
    private val downloadService: DownloadService,
    private val ioScope: CoroutineScope,
    private val probeDelegate: ExecBinProbeDelegate,
) {
    companion object {
        private const val TAG = "ExecBinChannel"
    }

    /** Descarga el paquete ZIP del bootstrap en `files/nano/bootstrap-aarch64.zip`. */
    fun handleDownloadBootstrap(call: MethodCall, result: MethodChannel.Result) {
        val url = call.arguments as? String
        if (url == null) {
            result.error("bad_args", "url requerido", null)
            return
        }

        ioScope.launch {
            try {
                downloadBootstrap(url) { pct, msg ->
                    Log.i(TAG, "bootstrap $pct%: $msg")
                }
                probeDelegate.postResult(result) { it.success(true) }
            } catch (e: Exception) {
                Log.e(TAG, "downloadBootstrap fallo: $url", e)
                probeDelegate.postResult(result) {
                    it.error("download_failed", e.message, e.stackTraceToString())
                }
            }
        }
    }

    /** Extrae el bootstrap delegando en [ExecBinBootstrapArchive.extractBootstrap]. */
    fun handleExtractBootstrap(call: MethodCall, result: MethodChannel.Result) {
        val zipPath = call.argument<String>("zipPath")
        val destDir = call.argument<String>("destDir")

        if (zipPath == null || destDir == null) {
            result.error("bad_args", "zipPath y destDir requeridos", null)
            return
        }

        ioScope.launch {
            try {
                val count = ExecBinBootstrapArchive.extractBootstrap(pathPolicy, zipPath, destDir)
                probeDelegate.postResult(result) {
                    it.success(mapOf("filesExtracted" to count))
                }
            } catch (e: Exception) {
                Log.e(TAG, "extractBootstrap fallo: zip=$zipPath dest=$destDir", e)
                probeDelegate.postResult(result) {
                    it.error("extract_failed", e.message, e.stackTraceToString())
                }
            }
        }
    }

    /** Verifica si `bin/bash` existe y es ejecutable; rechaza rutas vacías o nulas. */
    fun handleIsBootstrapInstalled(call: MethodCall, result: MethodChannel.Result) {
        val usrDir = call.arguments as? String
        if (usrDir.isNullOrBlank()) {
            result.success(false)
            return
        }
        val bash = File("$usrDir/bin/bash")
        result.success(bash.exists() && bash.canExecute())
    }

    /** Descarga un archivo genérico validando primero que `destPath` viva dentro de Nano. */
    fun handleDownloadFile(call: MethodCall, result: MethodChannel.Result) {
        val url = call.argument<String>("url")
        val destPath = call.argument<String>("destPath")

        if (url == null || destPath == null) {
            result.error("bad_args", "url y destPath requeridos", null)
            return
        }

        ioScope.launch {
            try {
                val destFile = pathPolicy.requireInsideNanoFiles(File(destPath), "destPath")
                downloadService.downloadToFile(url, destFile) { pct, _ ->
                    if (pct % 25 == 0) {
                        Log.i(TAG, "downloadFile $pct% -> $destPath")
                    }
                }
                probeDelegate.postResult(result) { it.success(true) }
            } catch (e: Exception) {
                probeDelegate.postResult(result) {
                    it.error("download_failed", e.message, null)
                }
            }
        }
    }

    private fun downloadBootstrap(urlStr: String, onProgress: (Int, String) -> Unit) {
        val destFile = pathPolicy.requireInsideNanoFiles(
            File(filesDir, "nano/bootstrap-aarch64.zip"),
            "bootstrap destino",
        )
        downloadService.downloadToFile(
            urlStr,
            destFile,
            readTimeoutMs = 60_000,
            maxBytes = DownloadService.BOOTSTRAP_MAX_DOWNLOAD_BYTES,
            onProgress = onProgress,
        )
    }
}
