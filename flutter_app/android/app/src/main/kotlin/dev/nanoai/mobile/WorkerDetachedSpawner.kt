package dev.nanoai.mobile

import android.os.Bundle
import android.os.Message
import android.os.Messenger
import android.util.Log
import java.util.UUID
import java.util.concurrent.Semaphore

/**
 * QUÉ HACE:
 * Ejecuta procesos detached (`Xvnc`, `openbox`, daemons) en el proceso `:nanoshell`
 * respetando el límite global de concurrencia (`Semaphore`).
 *
 * CÓMO FUNCIONA:
 * Adquiere un slot de [taskSlots] antes de crear el hilo; prepara el entorno nativo
 * mediante [WorkerRootfsPreloader], lanza `NanoshellBridge.workerSpawnDetached` y
 * devuelve el PID por [Messenger] liberando siempre el slot en `finally`.
 *
 * POR QUÉ:
 * Aplica SRP manteniendo `NanoshellWorkerService.kt` por debajo de 200 líneas y evita
 * agotamiento de hilos bajo ráfagas de procesos detached.
 */
internal object WorkerDetachedSpawner {
    private const val TAG = "nanoshell-worker"

    fun spawn(
        msg: Message,
        defaultDir: String,
        nativeLibDir: String,
        taskSlots: Semaphore,
        sendReply: (Messenger?, String, Bundle.() -> Unit) -> Unit,
    ) {
        val b = msg.data
        val binaryPath = b.getString("binaryPath") ?: return
        val argv = b.getStringArrayList("argv") ?: arrayListOf()
        val envPairs = b.getStringArrayList("envp") ?: arrayListOf()
        val taskId = b.getString(NanoshellWorkerService.EXTRA_TASK_ID) ?: "d${UUID.randomUUID()}"
        val dir = b.getString("filesDir") ?: defaultDir
        val replyTo = msg.replyTo

        if (!taskSlots.tryAcquire()) {
            sendReply(replyTo, taskId) { putInt(NanoshellWorkerService.EXTRA_PID, -1) }
            return
        }
        try {
            Thread({
                try {
                    val envp = WorkerRootfsPreloader
                        .withNativeRuntimeEnv(envPairs, dir, nativeLibDir)
                        .toTypedArray()
                    WorkerRootfsPreloader.preload(dir)
                    val pid = NanoshellBridge.workerSpawnDetached(binaryPath, argv.toTypedArray(), envp)
                    Log.i(TAG, "detached $taskId pid=$pid -> $binaryPath")
                    sendReply(replyTo, taskId) { putInt(NanoshellWorkerService.EXTRA_PID, pid) }
                } catch (e: Throwable) {
                    Log.e(TAG, "detached $taskId falló: $e")
                    sendReply(replyTo, taskId) { putInt(NanoshellWorkerService.EXTRA_PID, -1) }
                } finally {
                    taskSlots.release()
                }
            }, "worker-detach-$taskId").start()
        } catch (_: Throwable) {
            taskSlots.release()
            sendReply(replyTo, taskId) { putInt(NanoshellWorkerService.EXTRA_PID, -1) }
        }
    }
}
