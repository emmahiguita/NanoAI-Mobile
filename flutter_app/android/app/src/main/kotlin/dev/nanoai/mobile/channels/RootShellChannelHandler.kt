package dev.nanoai.mobile.channels

import android.os.Handler
import android.os.Looper
import dev.nanoai.mobile.BuildConfig
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * QUÉ HACE: Expone un backend root TIPADO: estado, vecinos ARP/NDP e interfaces.
 *
 * CÓMO FUNCIONA: Ejecuta comandos fijos con [RootShell] en un hilo de E/S y responde
 * en el hilo principal. Rechaza toda llamada en builds de Play Store.
 *
 * POR QUÉ EXISTE: Aísla la capacidad root del resto de la app y de la distribución.
 */
class RootShellChannelHandler : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "dev.nanoai.mobile/root"
    }

    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (BuildConfig.PLAY_STORE_BUILD) {
            result.error("ROOT_DISABLED", "El backend root se desactiva en Play Store", null)
            return
        }
        val command = when (call.method) {
            "status" -> listOf("id")
            "neighbors" -> listOf("ip", "neigh", "show")
            "interfaces" -> listOf("ip", "-o", "addr", "show")
            else -> {
                result.notImplemented()
                return
            }
        }
        io.execute {
            val out = RootShell.run(command)
            main.post {
                result.success(
                    mapOf(
                        "available" to out.available,
                        "isRoot" to (out.available && out.output.contains("uid=0")),
                        "output" to out.output,
                    ),
                )
            }
        }
    }

    /** Detiene el executor al destruir la Activity. */
    fun close() {
        io.shutdownNow()
    }
}
