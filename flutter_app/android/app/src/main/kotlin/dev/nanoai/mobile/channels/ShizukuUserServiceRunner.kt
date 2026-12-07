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
import java.util.concurrent.atomic.AtomicBoolean

/**
 * QUÉ HACE: Enlaza [PackageActionService] mediante Shizuku UserService, ejecuta una
 * acción tipada sobre [IPackageAction] y garantiza una única respuesta en el hilo UI.
 *
 * CÓMO FUNCIONA: Usa [AtomicBoolean] para evitar dobles llamadas a [MethodChannel.Result]
 * entre `onServiceConnected`, `onServiceDisconnected` y excepciones de `bindUserService`,
 * desvinculando el servicio inmediatamente tras resolver.
 *
 * POR QUÉ EXISTE: Separa el ciclo de enlace/desenlace Binder de [ShizukuPermissionBridge]
 * para evitar fugas de conexión y mantener ambos archivos `< 200` líneas.
 */
internal class ShizukuUserServiceRunner(
    private val activity: Activity,
    private val mainHandler: Handler,
) {
    /** Ejecuta [block] sobre el stub remoto y publica el texto devuelto en Flutter. */
    fun runString(result: MethodChannel.Result, block: (IPackageAction) -> String) {
        val replied = AtomicBoolean(false)
        val args = Shizuku.UserServiceArgs(
            ComponentName(activity, PackageActionService::class.java),
        )
        val connection = object : ServiceConnection {
            override fun onServiceConnected(name: ComponentName, service: IBinder) {
                val out = try {
                    block(IPackageAction.Stub.asInterface(service))
                } catch (_: Throwable) {
                    ""
                }
                if (replied.compareAndSet(false, true)) {
                    mainHandler.post { result.success(out) }
                }
                try {
                    Shizuku.unbindUserService(args, this, true)
                } catch (_: Throwable) {
                    // El servicio puede haberse desvinculado previamente sin impacto.
                }
            }

            override fun onServiceDisconnected(name: ComponentName) {
                if (replied.compareAndSet(false, true)) {
                    mainHandler.post { result.success("") }
                }
            }
        }
        try {
            Shizuku.bindUserService(args, connection)
        } catch (_: Throwable) {
            if (replied.compareAndSet(false, true)) {
                result.success("")
            }
        }
    }

    /** Ejecuta [block] sobre el stub remoto y publica el resultado booleano en Flutter. */
    fun run(result: MethodChannel.Result, block: (IPackageAction) -> Boolean) {
        val replied = AtomicBoolean(false)
        val args = Shizuku.UserServiceArgs(
            ComponentName(activity, PackageActionService::class.java),
        )
        val connection = object : ServiceConnection {
            override fun onServiceConnected(name: ComponentName, service: IBinder) {
                val ok = try {
                    block(IPackageAction.Stub.asInterface(service))
                } catch (_: Throwable) {
                    false
                }
                if (replied.compareAndSet(false, true)) {
                    mainHandler.post { result.success(ok) }
                }
                try {
                    Shizuku.unbindUserService(args, this, true)
                } catch (_: Throwable) {
                    // El servicio puede haberse desvinculado previamente sin impacto.
                }
            }

            override fun onServiceDisconnected(name: ComponentName) {
                if (replied.compareAndSet(false, true)) {
                    mainHandler.post { result.success(false) }
                }
            }
        }
        try {
            Shizuku.bindUserService(args, connection)
        } catch (_: Throwable) {
            if (replied.compareAndSet(false, true)) {
                result.success(false)
            }
        }
    }
}
