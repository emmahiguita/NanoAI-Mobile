// TermuxBridgeChannelHandler.kt — Puente opcional RUN_COMMAND hacia Termux externo y salud de procesos.
// QUÉ HACE: Expone el estado real de la app externa `com.termux`, permiso `RUN_COMMAND`,
//   riesgo de Phantom Process Killer (Android 12+) y exención de optimización de batería,
//   además de despachar comandos en segundo plano mediante `com.termux.RUN_COMMAND`.
// CÓMO FUNCIONA: Usa `PackageManager`, `PowerManager` y `Intent("com.termux.RUN_COMMAND")`
//   dirigido a `com.termux/.app.RunCommandService` con manejo seguro de `SecurityException`.
// POR QUÉ EXISTE: Permite integrar Termux F-Droid existente y diagnosticar límites del SO (< 145L).
package dev.nanoai.mobile.channels

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.PowerManager
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class TermuxBridgeChannelHandler(
    private val context: Context,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "dev.nanoai.mobile/termux_bridge"
        private const val TERMUX_PKG = "com.termux"
        private const val TERMUX_SVC = "com.termux.app.RunCommandService"
        private const val PERM_RUN_CMD = "com.termux.permission.RUN_COMMAND"
        private const val ACTION_RUN_CMD = "com.termux.RUN_COMMAND"
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "inspectEnvironment" -> result.success(inspectEnvironment())
            "runCommand" -> result.success(
                dispatchRunCommand(
                    executablePath = call.argument<String>("path")?.trim().orEmpty(),
                    arguments = call.argument<List<String>>("arguments") ?: emptyList(),
                    workDir = call.argument<String>("workDir")?.trim(),
                ),
            )
            else -> result.notImplemented()
        }
    }

    private fun inspectEnvironment(): Map<String, Any> {
        val appCtx = context.applicationContext
        val pm = appCtx.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val ignoringBattery = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            runCatching { pm?.isIgnoringBatteryOptimizations(appCtx.packageName) == true }
                .getOrDefault(false)
        } else {
            true
        }
        return mapOf(
            "termuxInstalled" to isTermuxInstalled(appCtx),
            "hasRunCommandPermission" to hasRunCommandPermission(appCtx),
            "sdkInt" to Build.VERSION.SDK_INT,
            "phantomProcessRisk" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S),
            "ignoringBatteryOptimizations" to ignoringBattery,
        )
    }

    private fun dispatchRunCommand(
        executablePath: String,
        arguments: List<String>,
        workDir: String?,
    ): Map<String, Any> {
        val appCtx = context.applicationContext
        if (!isTermuxInstalled(appCtx)) {
            return mapOf("ok" to false, "message" to "Termux (com.termux) no está instalado.")
        }
        if (!hasRunCommandPermission(appCtx)) {
            return mapOf(
                "ok" to false,
                "message" to "Falta el permiso com.termux.permission.RUN_COMMAND en Ajustes.",
            )
        }
        val allowedPrefix = executablePath.startsWith("/data/data/com.termux/files/usr/bin/") ||
            executablePath.startsWith("/system/bin/")
        if (!allowedPrefix || executablePath.contains("..")) {
            return mapOf(
                "ok" to false,
                "message" to "Ruta de binario no permitida para RUN_COMMAND: $executablePath",
            )
        }
        val intent = Intent(ACTION_RUN_CMD).apply {
            setClassName(TERMUX_PKG, TERMUX_SVC)
            putExtra("com.termux.RUN_COMMAND_PATH", executablePath)
            if (arguments.isNotEmpty()) {
                putExtra("com.termux.RUN_COMMAND_ARGUMENTS", arguments.toTypedArray())
            }
            if (!workDir.isNullOrEmpty()) {
                putExtra("com.termux.RUN_COMMAND_WORKDIR", workDir)
            }
            putExtra("com.termux.RUN_COMMAND_BACKGROUND", true)
        }
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                appCtx.startForegroundService(intent)
            } else {
                appCtx.startService(intent)
            }
            mapOf(
                "ok" to true,
                "message" to "Orden enviada a Termux RunCommandService (requiere allow-external-apps=true en ~/.termux/termux.properties).",
            )
        } catch (e: SecurityException) {
            mapOf(
                "ok" to false,
                "message" to "Termux rechazó la orden (verifica permiso RUN_COMMAND y allow-external-apps=true): ${e.message}",
            )
        } catch (e: Exception) {
            mapOf("ok" to false, "message" to "Error invocando Termux: ${e.message}")
        }
    }

    private fun isTermuxInstalled(appCtx: Context): Boolean = try {
        appCtx.packageManager.getPackageInfo(TERMUX_PKG, 0)
        true
    } catch (_: PackageManager.NameNotFoundException) {
        false
    }

    private fun hasRunCommandPermission(appCtx: Context): Boolean =
        ContextCompat.checkSelfPermission(appCtx, PERM_RUN_CMD) == PackageManager.PERMISSION_GRANTED
}
