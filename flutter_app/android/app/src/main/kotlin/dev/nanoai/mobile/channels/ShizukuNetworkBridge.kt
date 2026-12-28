package dev.nanoai.mobile.channels

import android.app.Activity
import android.os.Handler
import android.os.Looper
import dev.nanoai.mobile.BuildConfig
import io.flutter.plugin.common.MethodChannel

/**
 * QUÉ HACE: Expone sondas de red TIPADAS vía Shizuku (UID shell): vecinos ARP/NDP y
 * salida de `cmd wifi list-scan-results`.
 *
 * CÓMO FUNCIONA: Reutiliza [ShizukuUserServiceRunner] para enlazar el UserService y
 * ejecutar comandos FIJOS en el stub remoto. Nunca acepta entrada del usuario.
 *
 * POR QUÉ EXISTE: Da inventario LAN/Wi‑Fi sin root sin abrir un shell arbitrario.
 */
internal class ShizukuNetworkBridge(
    private val activity: Activity,
) {
    private val runner = ShizukuUserServiceRunner(
        activity,
        Handler(Looper.getMainLooper()),
    )

    /** Libera conexiones Shizuku activas al destruir la Activity. */
    fun close() = runner.close()

    /** Devuelve `ip neigh show` (IP/MAC/interfaz/estado) o "" si falla. */
    fun neighbors(result: MethodChannel.Result) {
        if (rejectIfPlayStore(result)) return
        runner.runString(result) { it.networkNeighbors() }
    }

    /** Devuelve la salida de `cmd wifi list-scan-results` o "" si falla. */
    fun wifiScanResults(result: MethodChannel.Result) {
        if (rejectIfPlayStore(result)) return
        runner.runString(result) { it.wifiScanResults() }
    }

    /** Lista package → UID (`pm list packages -U`). */
    fun packageUids(result: MethodChannel.Result) {
        if (rejectIfPlayStore(result)) return
        runner.runString(result) { it.packageUids() }
    }

    /** Consumo de red del UID indicado (`dumpsys netstats --uid`). */
    fun networkStats(uid: Int, result: MethodChannel.Result) {
        if (rejectIfPlayStore(result)) return
        if (uid < 0 || uid > 99999) {
            result.error("UID_INVALID", "UID fuera de rango", null)
            return
        }
        runner.runString(result) { it.networkStats(uid) }
    }

    private fun rejectIfPlayStore(result: MethodChannel.Result): Boolean {
        if (!BuildConfig.PLAY_STORE_BUILD) return false
        result.error(
            "SHIZUKU_DISABLED",
            "Shizuku se desactiva en builds de Play Store",
            null,
        )
        return true
    }
}
