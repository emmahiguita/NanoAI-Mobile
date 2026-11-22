package dev.nanoai.mobile.telemetry

import android.app.ActivityManager
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.display.DisplayManager
import android.os.Build
import android.os.PowerManager
import android.view.Display
import java.io.File

/**
 * HardwareCapabilityProbe — Sonda universal de capacidades de hardware para inferencia local.
 *
 * QUÉ: Detecta SoC, memoria, núcleos, tasa de refresco, APIs gráficas (OpenCL, Vulkan) y backends.
 * CÓMO: Consultas agnósticas al SDK de Android sin asumir marcas ni modelos específicos.
 * POR QUÉ: Permite a Nano adaptarse dinámicamente a Qualcomm, MediaTek, Tensor o Exynos.
 */
object HardwareCapabilityProbe {

    fun probe(context: Context): Map<String, Any?> {
        val actManager = context.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
        val memInfo = ActivityManager.MemoryInfo().also { actManager?.getMemoryInfo(it) }
        val pwrManager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val dispManager = context.getSystemService(Context.DISPLAY_SERVICE) as? DisplayManager

        val openClPaths = listOf(
            "/vendor/lib64/libOpenCL.so",
            "/system/lib64/libOpenCL.so",
            "/vendor/lib/libOpenCL.so",
            "/system/vendor/lib64/libOpenCL.so",
            "/system/vendor/lib/libOpenCL.so",
        )
        val hasOpenCl = openClPaths.any { File(it).exists() }
        val hasVulkan = context.packageManager.hasSystemFeature(PackageManager.FEATURE_VULKAN_HARDWARE_LEVEL)

        val maxFps = dispManager?.displays?.flatMap { it.supportedModes.toList() }
            ?.map { it.refreshRate }
            ?.maxOrNull() ?: 60.0f

        val socModel = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            Build.SOC_MODEL
        } else {
            Build.HARDWARE
        }

        val thermalStatus = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            pwrManager?.currentThermalStatus ?: -1
        } else {
            -1
        }

        return mapOf(
            "device" to mapOf(
                "brand" to Build.BRAND,
                "manufacturer" to Build.MANUFACTURER,
                "model" to Build.MODEL,
                "device" to Build.DEVICE,
                "board" to Build.BOARD,
                "hardware" to Build.HARDWARE,
                "socModel" to socModel,
                "apiLevel" to Build.VERSION.SDK_INT,
                "androidRelease" to Build.VERSION.RELEASE,
                "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
            ),
            "memory" to mapOf(
                "totalRamBytes" to memInfo.totalMem,
                "availRamBytes" to memInfo.availMem,
                "thresholdBytes" to memInfo.threshold,
                "isLowRamDevice" to (actManager?.isLowRamDevice ?: false),
                "lowMemory" to memInfo.lowMemory,
            ),
            "compute" to mapOf(
                "cpuCores" to Runtime.getRuntime().availableProcessors(),
                "hasOpenCl" to hasOpenCl,
                "hasVulkan" to hasVulkan,
                "maxRefreshRateHz" to maxFps,
                "thermalStatus" to thermalStatus,
            ),
            "litertBackends" to mapOf(
                "cpuSupported" to true,
                "gpuSupported" to (hasOpenCl || hasVulkan),
                "npuSupported" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S),
                "tensorSupported" to (Build.MANUFACTURER.equals("Google", ignoreCase = true)),
            ),
        )
    }
}
