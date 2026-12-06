package dev.nanoai.mobile.performance

import android.content.Context
import android.os.Build
import android.os.PerformanceHintManager
import android.os.Process
import android.util.Log

/**
 * NanoPerformanceEngine — Motor de rendimiento ADPF (Android Dynamic Performance Framework).
 *
 * Responsabilidad Única (SRP):
 * Administrar sesiones de PerformanceHintManager (API 31+) e informar al scheduler
 * de Linux (EAS) de los hilos reales de cómputo y duraciones de ciclo en nanosegundos.
 */
class NanoPerformanceEngine(
    private val context: Context,
    private val thermalMonitor: NanoThermalMonitor,
) {
    companion object {
        private const val TAG = "NanoPerformanceEngine"

        const val MODE_ECO = "eco"
        const val MODE_BALANCED = "balanced"
        const val MODE_TURBO = "turbo"
        const val LANE_DEFAULT = "default"
        const val LANE_INFERENCE = "inference"

        // Duraciones objetivo predeterminadas por ciclo de trabajo (nanosegundos)
        const val DURATION_TURBO_NS = 16_666_666L    // ~16.6ms (Alta reactividad)
        const val DURATION_BALANCED_NS = 33_333_333L // ~33.3ms (Sostenible)
        const val DURATION_ECO_NS = 66_666_666L      // ~66.6ms (Ahorro de batería)
    }

    private val hintManager: PerformanceHintManager? by lazy {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            try {
                context.getSystemService(Context.PERFORMANCE_HINT_SERVICE) as? PerformanceHintManager
            } catch (e: Exception) {
                Log.w(TAG, "No se pudo obtener PerformanceHintManager: ${e.message}")
                null
            }
        } else null
    }

    private val sessions = HashMap<String, PerformanceHintManager.Session>(3)
    private val tidsByLane = HashMap<String, IntArray>(3)
    private var currentMode = MODE_BALANCED
    private var currentTargetDurationNs = DURATION_BALANCED_NS

    val isAdpfSupported: Boolean
        get() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && hintManager != null

    init {
        // Escucha cambios térmicos para autoprotección de hardware
        thermalMonitor.addListener { status ->
            onThermalStateChanged(status)
        }
    }

    /** Registra los thread IDs (TIDs) reales del carril indicado para darles prioridad CPU. */
    @Synchronized
    fun registerWorkerThreads(tids: IntArray, lane: String = LANE_DEFAULT) {
        val validTids = if (tids.isNotEmpty()) tids else intArrayOf(Process.myTid())
        tidsByLane[lane] = validTids
        Log.i(TAG, "Worker threads [$lane]: ${validTids.joinToString()}")
        if (sessions[lane] != null) startSession(currentMode, currentTargetDurationNs, lane)
    }

    /** Activa o actualiza el modo de rendimiento (eco, balanced, turbo) en el carril dado. */
    @Synchronized
    fun setMode(mode: String, lane: String = LANE_DEFAULT): Boolean {
        currentMode = mode.lowercase()
        val targetNs = when (currentMode) {
            MODE_TURBO -> DURATION_TURBO_NS
            MODE_BALANCED -> DURATION_BALANCED_NS
            MODE_ECO -> DURATION_ECO_NS
            else -> DURATION_BALANCED_NS
        }
        return startSession(currentMode, targetNs, lane)
    }

    fun getMode(): String = currentMode

    /** Inicia o reconfigura la sesión ADPF del carril según el modo y duración requerida. */
    @Synchronized
    fun startSession(mode: String, targetDurationNs: Long, lane: String = LANE_DEFAULT): Boolean {
        if (!isAdpfSupported) return false
        currentTargetDurationNs = targetDurationNs
        currentMode = mode

        // En modo ECO o bajo estrés térmico severo, cerrar sesión ADPF deja caer
        // los relojes CPU a reposo profundo (ahorro máximo sin mantener piso EAS).
        val thermalStatus = thermalMonitor.getCurrentStatus()
        if (mode == MODE_ECO || thermalStatus >= NanoThermalMonitor.STATUS_SEVERE) {
            if (thermalStatus >= NanoThermalMonitor.STATUS_SEVERE) {
                Log.w(TAG, "Estrés térmico ($thermalStatus): carril $lane forzado a ECO.")
            }
            closeSession(lane)
            return false
        }

        // Predicción térmica anticipada (10s): degrada TURBO -> BALANCED antes del throttling.
        val headroom = thermalMonitor.getThermalHeadroom(10)
        val effectiveMode = if (mode == MODE_TURBO && !headroom.isNaN() && headroom >= 0.85f) {
            Log.w(TAG, "ThermalHeadroom=$headroom >= 0.85: degradando TURBO -> BALANCED.")
            currentMode = MODE_BALANCED
            currentTargetDurationNs = DURATION_BALANCED_NS
            MODE_BALANCED
        } else mode

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            try {
                closeSession(lane)
                val tids = tidsByLane[lane] ?: intArrayOf(Process.myTid())
                val session = hintManager?.createHintSession(tids, currentTargetDurationNs) ?: return false
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
                    session.setPreferPowerEfficiency(effectiveMode == MODE_BALANCED && !headroom.isNaN() && headroom >= 0.70f)
                }
                sessions[lane] = session
                Log.i(TAG, "Sesión ADPF [$lane] Modo=$effectiveMode, Target=${currentTargetDurationNs / 1_000_000}ms, TIDs=${tids.size}")
                return true
            } catch (e: Exception) {
                Log.w(TAG, "Fallo al crear sesión ADPF [$lane]: ${e.message}")
            }
        }
        return false
    }

    /** Reporta la duración real del ciclo de inferencia/cómputo procesado en el carril. */
    fun reportActualWorkDuration(durationNs: Long, lane: String = LANE_DEFAULT) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            runCatching { sessions[lane]?.reportActualWorkDuration(durationNs) }
        }
    }

    /** Actualiza la duración objetivo de la sesión del carril sin recrearla. */
    fun updateTargetWorkDuration(targetDurationNs: Long, lane: String = LANE_DEFAULT) {
        currentTargetDurationNs = targetDurationNs
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            runCatching { sessions[lane]?.updateTargetWorkDuration(targetDurationNs) }
        }
    }

    /** Maneja la autoprotección ante calentamiento del SoC. */
    private fun onThermalStateChanged(status: Int) {
        when (status) {
            NanoThermalMonitor.STATUS_MODERATE -> {
                Log.w(TAG, "Alerta térmica MODERATE: reduciendo objetivo de sesión a BALANCED.")
                if (currentMode == MODE_TURBO) {
                    setMode(MODE_BALANCED)
                }
            }
            NanoThermalMonitor.STATUS_SEVERE,
            NanoThermalMonitor.STATUS_CRITICAL,
            NanoThermalMonitor.STATUS_EMERGENCY,
            NanoThermalMonitor.STATUS_SHUTDOWN -> {
                Log.e(TAG, "Peligro térmico ($status): cerrando sesión ADPF para permitir enfriamiento.")
                closeSession()
            }
        }
    }

    /**
     * Cierra de inmediato el boost ADPF del carril tras terminar una ráfaga (Race-to-Idle)
     * para pasar a ahorro extremo en reposo sin afectar otros carriles activos.
     */
    @Synchronized
    fun enterIdlePowerSave(lane: String = LANE_DEFAULT) {
        if (lane == LANE_DEFAULT) {
            currentMode = MODE_ECO
            currentTargetDurationNs = DURATION_ECO_NS
        }
        closeSession(lane)
    }

    @Synchronized
    fun closeSession(lane: String? = null) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        if (lane != null) {
            runCatching { sessions.remove(lane)?.close() }
            return
        }
        sessions.values.forEach { runCatching { it.close() } }
        sessions.clear()
    }

    fun close() {
        closeSession()
    }
}
