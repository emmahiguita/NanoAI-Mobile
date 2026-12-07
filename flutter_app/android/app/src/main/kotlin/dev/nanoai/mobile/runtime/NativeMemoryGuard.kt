package dev.nanoai.mobile.runtime

import android.app.ActivityManager
import android.content.Context
import android.os.SystemClock
import android.util.Log
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.io.File

/**
 * NativeMemoryGuard — Guardia central de RAM nativa para inferencia local.
 *
 * QUÉ HACE: Consulta `ActivityManager.MemoryInfo` para clasificar la memoria real del dispositivo,
 * validar admisión pre-flight antes de cargar pesos JNI (LiteRT/MNN), calcular timeouts ociosos
 * adaptativos y decidir si conviene precargar GGUF en page cache.
 * CÓMO FUNCIONA: Lee el estado de memoria del SO sin bloquear el hilo principal y calcula un
 * margen de seguridad proporcional al tamaño real del paquete de modelo en disco.
 * POR QUÉ EXISTE: Evita muertes silenciosas por LMK (SIGKILL) en teléfonos de 2–4 GB sin penalizar
 * la velocidad ni la retención en caliente en gamas media (6–8 GB) y alta (12+ GB).
 */
object NativeMemoryGuard {
    private const val TAG = "NativeMemoryGuard"
    private const val GIB = 1024.0 * 1024.0 * 1024.0
    private const val MIB = 1024L * 1024L

    @Volatile private var appContext: Context? = null

    fun configure(context: Context) {
        appContext = context.applicationContext
    }

    /** Paquetes ligeros auditados del catálogo, admitidos bajo estrés térmico SEVERE. */
    fun isLightPackage(path: String): Boolean {
        val name = File(path).name
        return name == "qwen3_0.6b_nothink_q4_block32_ekv1280.litertlm" ||
            name == "LFM2.5-230M_int8.litertlm"
    }

    /** RAM física total en GiB; devuelve 0.0 si el contexto aún no está configurado. */
    fun totalRamGb(context: Context? = appContext): Double {
        val mem = readMemoryInfo(context) ?: return 0.0
        return mem.totalMem.toDouble() / GIB
    }

    /** Verdadero en equipos Android Go o con <= 4.5 GiB de RAM física. */
    fun isLowRamDevice(context: Context? = appContext): Boolean {
        val ctx = context ?: return false
        val am = ctx.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager ?: return false
        if (am.isLowRamDevice) return true
        val mem = ActivityManager.MemoryInfo().also { am.getMemoryInfo(it) }
        return mem.totalMem > 0L && (mem.totalMem.toDouble() / GIB) <= 4.5
    }

    /**
     * Escala la retención ociosa de pesos según la RAM real del teléfono:
     * - <= 1.8 GB: 10 s (modo supervivencia 1 GB RAM)
     * - <= 4.5 GB: 30 s (libera rápido sin enfriar turnos consecutivos)
     * - 6–8 GB: baseMs (90 s)
     * - > 8.5 GB: 180 s (máxima velocidad de respuesta en gama alta)
     */
    fun adaptiveIdleTimeoutMs(baseMs: Long, context: Context? = appContext): Long {
        val ctx = context ?: appContext
        val totalGb = totalRamGb(ctx)
        val ramTimeout = when {
            totalGb <= 0.0 -> baseMs
            totalGb <= 1.8 -> minOf(baseMs, 10_000L)
            totalGb <= 4.5 -> minOf(baseMs, 30_000L)
            totalGb > 8.5 -> maxOf(baseMs, 180_000L)
            else -> baseMs
        }
        return if (ctx != null && HardwareTuningProfile.isPowerSaveActive(ctx)) {
            minOf(ramTimeout, 30_000L)
        } else {
            ramTimeout
        }
    }

    /**
     * Solo precarga GGUF al page cache en equipos con > 4.5 GiB.
     * En <= 4 GB forzar `--preload` expulsa memoria de Flutter/WebView y provoca thrashing.
     */
    fun shouldPreloadGguf(context: Context): Boolean = !isLowRamDevice(context)

    /**
     * Comprueba si la RAM disponible del SO permite alojar el modelo sin disparar LMK.
     * Lanza [IllegalStateException] recuperable con código `LOW_MEMORY` cuando no cabe.
     */
    fun checkModelAdmission(path: String, engine: String, context: Context? = appContext) {
        val mem = readMemoryInfo(context) ?: return
        val modelBytes = estimatePackageBytes(File(path))
        if (modelBytes <= 0L) return

        val totalGb = totalRamGb(context)
        val extremeLow = totalGb > 0.0 && totalGb <= 1.8
        val lowRam = isLowRamDevice(context)
        val reserveBytes = when {
            extremeLow -> 160L * MIB
            lowRam -> 220L * MIB
            else -> 320L * MIB
        }
        val requiredBytes = (modelBytes * 1.15).toLong() + reserveBytes
        if (mem.availMem >= requiredBytes && !mem.lowMemory) return

        val availMb = mem.availMem / MIB
        val reqMb = requiredBytes / MIB
        Log.w(TAG, "LOW_MEMORY $engine path=${File(path).name} availMb=$availMb reqMb=$reqMb")
        val hint = if (extremeLow) {
            "Usa un proveedor API en la nube para evitar cierres en equipos de 1 GB RAM."
        } else {
            "Cierra otras apps o usa Qwen3-0.6B."
        }
        throw IllegalStateException(
            "LOW_MEMORY: RAM disponible insuficiente (${availMb} MB libres, " +
                "se requieren ~${reqMb} MB). $hint",
        )
    }

    private fun readMemoryInfo(context: Context?): ActivityManager.MemoryInfo? {
        val ctx = context ?: return null
        val am = ctx.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager ?: return null
        return ActivityManager.MemoryInfo().also { am.getMemoryInfo(it) }
    }

    private fun estimatePackageBytes(target: File): Long {
        if (!target.exists()) return 0L
        if (target.isFile) return target.length()
        return target.walkTopDown().maxDepth(2).filter { it.isFile }.sumOf { it.length() }
    }

    /**
     * Lanza un temporizador de descarga ociosa que combina el presupuesto adaptativo de RAM
     * con la presión térmica actual, invocando [onExpire] solo cuando vence el tiempo real.
     */
    fun launchAdaptiveIdleUnload(
        scope: CoroutineScope,
        baseTimeoutMs: Long,
        lastActivityAt: () -> Long,
        onExpire: suspend (Long) -> Unit,
    ): Job = scope.launch {
        val baseMs = adaptiveIdleTimeoutMs(baseTimeoutMs)
        while (true) {
            val timeoutMs = InferenceThermalGuard.warmIdleTimeoutMs(baseMs)
            val remainingMs = timeoutMs - (SystemClock.elapsedRealtime() - lastActivityAt())
            if (remainingMs > 0L) {
                delay(remainingMs.coerceAtMost(15_000L))
                continue
            }
            onExpire(InferenceThermalGuard.warmIdleTimeoutMs(baseMs))
            return@launch
        }
    }
}
