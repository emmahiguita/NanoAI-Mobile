package dev.nanoai.mobile

import android.content.Context
import android.os.Bundle
import android.os.Message
import android.os.ParcelFileDescriptor
import android.util.Log
import java.util.UUID

/**
 * QUÉ HACE:
 * Fachada pública del cliente Binder hacia el proceso worker `:nanoshell`.
 *
 * CÓMO FUNCIONA:
 * Delega el ciclo de vida del enlace a [WorkerBinderConnection] y las llamadas
 * petición/respuesta a [WorkerMessengerRpc].
 *
 * POR QUÉ:
 * Aísla `fork()+dlopen` fuera del proceso principal (Flutter/GPU) con responsabilidades
 * separadas y `< 200` líneas.
 */
class WorkerClient(private val ctx: Context) {

    companion object {
        private const val TAG = "nanoshell-client"
        const val MSG_SPAWN = 1
        const val MSG_SPAWN_DETACHED = 3
        const val MSG_KILL = 4
        const val MSG_OPEN_FD = 5
        const val MSG_IS_PID_ALIVE = 6
        const val MSG_KILL_PID = 7
    }

    private val conn = WorkerBinderConnection(ctx)

    fun disconnect() = conn.markShuttingDown { kill() }

    fun kill() {
        val m = conn.messenger ?: return
        runCatching {
            m.send(Message.obtain(null, MSG_KILL))
            Log.i(TAG, "MSG_KILL enviado al worker")
        }.onFailure { Log.w(TAG, "kill fallo: $it") }
    }

    fun spawn(
        binaryPath: String,
        argv: List<String>,
        envp: List<String>,
        ldPreload: String?,
        taskId: String,
        filesDir: String,
    ): Boolean {
        val m = conn.connectedMessenger("spawn($binaryPath)") ?: return false
        fun buildMsg() = Message.obtain(null, MSG_SPAWN).apply {
            data = Bundle().apply {
                putString("binaryPath", binaryPath)
                putStringArrayList("argv", ArrayList(argv))
                putStringArrayList("envp", ArrayList(envp))
                putString("ldPreload", ldPreload)
                putString(NanoshellWorkerService.EXTRA_TASK_ID, taskId)
                putString("filesDir", filesDir)
            }
        }
        return try {
            m.send(buildMsg()); true
        } catch (e: Exception) {
            Log.w(TAG, "send fallo ($e) — reintentando bind")
            conn.invalidateAndRebind()
            val retryM = conn.connectedMessenger("spawnRetry($binaryPath)") ?: return false
            runCatching { retryM.send(buildMsg()); true }.getOrDefault(false)
        }
    }

    fun spawnDetached(binaryPath: String, argv: List<String>, envp: List<String>, taskId: String): Int {
        val m = conn.connectedMessenger("spawnDetached($binaryPath)") ?: return -1
        return WorkerMessengerRpc.call(m, MSG_SPAWN_DETACHED, taskId, "nano-detached-$taskId", 20, {
            putString("binaryPath", binaryPath)
            putStringArrayList("argv", ArrayList(argv))
            putStringArrayList("envp", ArrayList(envp))
            putString("filesDir", ctx.filesDir.absolutePath)
        }) { it.getInt(NanoshellWorkerService.EXTRA_PID, -1) } ?: -1
    }

    fun isPidAlive(pid: Int): Boolean {
        if (pid <= 0) return false
        val m = conn.connectedMessenger("isPidAlive($pid)") ?: return false
        val tid = "alive${UUID.randomUUID()}"
        return WorkerMessengerRpc.call(m, MSG_IS_PID_ALIVE, tid, "nano-alive", 3, {
            putInt("pid", pid)
        }) { it.getBoolean("alive", false) } == true
    }

    fun killPid(pid: Int): Boolean {
        if (pid <= 0) return false
        val m = conn.connectedMessenger("killPid($pid)") ?: return false
        val tid = "kill${UUID.randomUUID()}"
        return WorkerMessengerRpc.call(m, MSG_KILL_PID, tid, "nano-kill", 3, {
            putInt("pid", pid)
        }) { it.getBoolean("killed", false) } == true
    }

    fun killTask(taskId: String): Boolean {
        if (taskId.isBlank()) return false
        val m = conn.connectedMessenger("killTask($taskId)") ?: return false
        return WorkerMessengerRpc.call(m, NanoshellWorkerService.MSG_KILL_TASK, taskId, "nano-kill-task", 3, {}, {
            it.getBoolean("killed", false)
        }) == true
    }

    fun openModelFd(uri: String, pfd: ParcelFileDescriptor): String? {
        val m = conn.connectedMessenger("openModelFd") ?: return null
        val tid = "fd${UUID.randomUUID()}"
        return WorkerMessengerRpc.call(m, MSG_OPEN_FD, tid, "nano-openfd", 10, {
            putString("uri", uri)
            putParcelable("fd", pfd)
        }) { it.getString("fdPath") }
    }

    fun killWorker(): Boolean {
        if (conn.shuttingDown && conn.messenger == null) return false
        val m = conn.messenger ?: return false
        return runCatching {
            m.send(Message.obtain(null, MSG_KILL))
            conn.markShuttingDown {}
            true
        }.getOrElse { Log.e(TAG, "sendKill fallo: $it"); false }
    }
}
