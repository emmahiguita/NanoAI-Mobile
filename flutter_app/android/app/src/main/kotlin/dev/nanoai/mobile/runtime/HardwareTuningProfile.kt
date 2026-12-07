package dev.nanoai.mobile.runtime

import android.content.Context
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import java.io.File

/**
 * HardwareTuningProfile — Adaptación automática a los componentes reales del móvil.
 *
 * QUÉ HACE: Ajusta hilos de inferencia (LiteRT y GGUF), selección de backend GPU/CPU y modo
 * ADPF (Turbo vs. Balanced) según núcleos CPU, disponibilidad real de OpenCL, RAM física y
 * estado térmico del SoC.
 * CÓMO FUNCIONA: Combina `availableProcessors`, detección de `libOpenCL.so`, `NativeMemoryGuard`
 * y `PowerManager.currentThermalStatus` sin hardcodear marcas ni modelos.
 * POR QUÉ EXISTE: Maximiza velocidad en gama media/alta (hasta 6 hilos + GPU OpenCL + Turbo)
 * mientras protege fluidez UI y estabilidad en gama baja y 1 GB RAM sin perder funciones.
 */
object HardwareTuningProfile {

    private val openClPaths = listOf(
        "/vendor/lib64/libOpenCL.so",
        "/system/lib64/libOpenCL.so",
        "/system/vendor/lib64/libOpenCL.so",
    )

    @Volatile private var cachedOpenCl: Boolean? = null

    /** Verifica una sola vez si existe driver OpenCL 64-bit utilizable en el sistema. */
    fun hasOpenCl(): Boolean = cachedOpenCl ?: openClPaths.any { File(it).exists() }
        .also { cachedOpenCl = it }

    /**
     * Detecta si Android está en Ahorro de Batería o si la batería está <= 20% sin cargador.
     * Permite priorizar eficiencia por vatio sin desactivar ninguna función de la app.
     */
    fun isPowerSaveActive(context: Context): Boolean {
        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        if (pm?.isPowerSaveMode == true) return true
        val bm = context.getSystemService(Context.BATTERY_SERVICE) as? BatteryManager ?: return false
        val level = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
        val charging = bm.isCharging
        return level in 1..20 && !charging
    }

    /**
     * Calcula hilos óptimos para LiteRT combinando núcleos, RAM física, batería y factor térmico.
     * En ahorro de batería limita a 3 hilos (punto óptimo rendimiento/vatio).
     */
    fun optimalLiteRtThreads(context: Context, thermalScale: Double = 1.0): Int {
        var base = baseThreadsForHardware(context)
        if (isPowerSaveActive(context)) base = base.coerceAtMost(3)
        return (base * thermalScale).toInt().coerceIn(1, base)
    }

    /** Hilos óptimos para `nanortime` (GGUF) según núcleos reales, RAM física y batería. */
    fun optimalGgufThreads(context: Context): Int {
        val base = baseThreadsForHardware(context)
        return if (isPowerSaveActive(context)) base.coerceAtMost(3) else base
    }

    /**
     * Resuelve el backend óptimo para LiteRT sin romper peticiones explícitas de CPU:
     * - En <= 4.5 GB RAM o sin OpenCL real: usa CPU XNNPACK (evita picos de VRAM/compilación).
     * - En > 4.5 GB RAM con OpenCL: usa GPU (con fallback automático a CPU en el supervisor).
     */
    fun resolveLiteRtBackend(context: Context, requested: String?): String {
        if (requested == "cpu") return "cpu"
        if (NativeMemoryGuard.isLowRamDevice(context) || !hasOpenCl()) return "cpu"
        return "gpu"
    }

    /**
     * Activa `MODE_TURBO` (ráfaga tipo gaming ADPF) durante inferencia cuando hay margen
     * de batería, RAM y temperatura; en ahorro de batería, calor moderado o 1 GB usa `BALANCED`.
     */
    fun shouldUseTurboMode(context: Context): Boolean {
        val totalGb = NativeMemoryGuard.totalRamGb(context)
        if (totalGb > 0.0 && totalGb <= 1.8) return false
        if (isPowerSaveActive(context)) return false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
            val thermal = pm?.currentThermalStatus ?: PowerManager.THERMAL_STATUS_NONE
            if (thermal >= PowerManager.THERMAL_STATUS_MODERATE) return false
        }
        return true
    }

    private fun baseThreadsForHardware(context: Context): Int {
        val cores = Runtime.getRuntime().availableProcessors().coerceAtLeast(1)
        val totalGb = NativeMemoryGuard.totalRamGb(context)
        return when {
            cores <= 2 || (totalGb > 0.0 && totalGb <= 1.8) -> 2.coerceAtMost(cores)
            cores <= 4 || (totalGb > 0.0 && totalGb <= 4.5) -> 3.coerceAtMost(cores)
            cores >= 8 && totalGb > 8.5 -> 6
            else -> 4.coerceAtMost(cores)
        }
    }
}
