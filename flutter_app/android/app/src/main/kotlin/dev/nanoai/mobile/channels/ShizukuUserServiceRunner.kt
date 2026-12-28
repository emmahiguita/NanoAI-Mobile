package dev.nanoai.mobile.channels

import android.app.Activity
import android.content.ComponentName
import android.content.ServiceConnection
import android.os.Handler
import android.os.IBinder
import dev.nanoai.mobile.shizuku.IPackageAction
import dev.nanoai.mobile.shizuku.PackageActionService
import io.flutter.plugin.common.MethodChannel
import rikka.shizuku.Shizuku
import java.util.Collections
import java.util.IdentityHashMap
import java.util.concurrent.atomic.AtomicBoolean

/**
 * QUÉ HACE: Enlaza [PackageActionService] mediante Shizuku UserService, ejecuta una
 * acción tipada sobre [IPackageAction] y garantiza una única respuesta en el hilo UI.
 *
 * CÓMO FUNCIONA: Unifica la lógica Binder genérica (`runTyped`), rastrea las conexiones
 * activas hasta responder o desconectar, y rechaza llamadas pendientes con `activity_destroyed`
 * al invocar [close] desde `MainActivity.onDestroy`.
 *
 * POR QUÉ EXISTE: Separa el ciclo de enlace/desenlace Binder de [ShizukuPermissionBridge]
 * y [ShizukuNetworkBridge] evitando fugas de `MethodChannel.Result` o `ServiceConnection`.
 */
internal class ShizukuUserServiceRunner(
    private val activity: Activity,
    private val mainHandler: Handler,
) {
    private class PendingBinding(
        val args: Shizuku.UserServiceArgs,
        val connection: ServiceConnection,
        val replied: AtomicBoolean,
        val onDestroy: () -> Unit,
    )

    private val closed = AtomicBoolean(false)
    private val pending = Collections.synchronizedSet(
        Collections.newSetFromMap(IdentityHashMap<PendingBinding, Boolean>()),
    )

    /** Ejecuta [block] sobre el stub remoto y publica el texto devuelto en Flutter. */
    fun runString(result: MethodChannel.Result, block: (IPackageAction) -> String) =
        runTyped(result, "", block)

    /** Ejecuta [block] sobre el stub remoto y publica el resultado booleano en Flutter. */
    fun run(result: MethodChannel.Result, block: (IPackageAction) -> Boolean) =
        runTyped(result, false, block)

    /** Desvincula conexiones pendientes y rechaza resultados antes de destruir la Activity. */
    fun close() {
        if (!closed.compareAndSet(false, true)) return
        val snapshot = synchronized(pending) {
            pending.toList().also { pending.clear() }
        }
        snapshot.forEach { it.onDestroy() }
    }

    private fun <T : Any> runTyped(
        result: MethodChannel.Result,
        fallback: T,
        block: (IPackageAction) -> T,
    ) {
        if (closed.get()) {
            result.error("activity_destroyed", "Activity destruida antes de enlazar Shizuku", null)
            return
        }
        val replied = AtomicBoolean(false)
        val args = Shizuku.UserServiceArgs(
            ComponentName(activity, PackageActionService::class.java),
        )
        lateinit var entry: PendingBinding
        val connection = object : ServiceConnection {
            override fun onServiceConnected(name: ComponentName, service: IBinder) {
                pending.remove(entry)
                val out = try {
                    block(IPackageAction.Stub.asInterface(service))
                } catch (_: Throwable) {
                    fallback
                }
                if (replied.compareAndSet(false, true)) {
                    mainHandler.post { result.success(out) }
                }
                unbindSafely(args, this)
            }

            override fun onServiceDisconnected(name: ComponentName) {
                pending.remove(entry)
                if (replied.compareAndSet(false, true)) {
                    mainHandler.post { result.success(fallback) }
                }
            }
        }
        entry = PendingBinding(args, connection, replied) {
            if (replied.compareAndSet(false, true)) {
                result.error("activity_destroyed", "Activity destruida durante enlace Shizuku", null)
            }
            unbindSafely(args, connection)
        }
        pending.add(entry)
        try {
            Shizuku.bindUserService(args, connection)
        } catch (_: Throwable) {
            pending.remove(entry)
            if (replied.compareAndSet(false, true)) {
                result.success(fallback)
            }
        }
    }

    private fun unbindSafely(args: Shizuku.UserServiceArgs, connection: ServiceConnection) {
        try {
            Shizuku.unbindUserService(args, connection, true)
        } catch (_: Throwable) {
            // El servicio puede haberse desvinculado previamente sin impacto.
        }
    }
}
