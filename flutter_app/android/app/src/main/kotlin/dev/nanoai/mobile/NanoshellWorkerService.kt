package dev.nanoai.mobile

import android.app.Service
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Message
import android.os.Messenger
import android.os.ParcelFileDescriptor
import android.util.Log
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Semaphore

/**
 * Proceso worker `:nanoshell` aislado sin Flutter ni GPU para `fork+dlopen` seguro.
 *
 * QUÉ HACE: recibe órdenes por Binder `Messenger` para ejecutar binarios del rootfs,
 * lanzar/supervisar daemons detached (`Xvnc`, `openbox`), cancelar tareas y registrar FDs SAF.
 * CÓMO FUNCIONA: delega la precarga de librerías a [WorkerRootfsPreloader] y los FDs SAF a
 * [WorkerModelFdStore], manteniendo el aislamiento de grupo de procesos para apagado seguro.
 */
class NanoshellWorkerService : Service() {

    companion object {
        const val MSG_SPAWN = 1
        const val MSG_RESULT = 2
        const val MSG_SPAWN_DETACHED = 3
        const val MSG_KILL = 4
        const val MSG_OPEN_FD = 5
        const val MSG_IS_PID_ALIVE = 6
        const val MSG_KILL_PID = 7
        const val MSG_KILL_TASK = 8
        const val EXTRA_OUT = "nanoai.worker.out"
        const val EXTRA_ERR = "nanoai.worker.err"
        const val EXTRA_RC = "nanoai.worker.rc"
        const val EXTRA_TASK_ID = "nanoai.worker.task"
        const val EXTRA_PID = "nanoai.worker.pid"
        const val CHANNEL_WORKER = "com.nanoai/worker"
        private const val TAG = "nanoshell-worker"
    }

    private class ActiveTask {
        @Volatile var cancelled = false
        val finished = CountDownLatch(1)
    }

    private val fdStore = WorkerModelFdStore()
    private val taskSlots = Semaphore(64)
    private val activeTasks = ConcurrentHashMap<String, ActiveTask>()

    private val handler = object : Handler(Looper.getMainLooper()) {
        override fun handleMessage(msg: Message) {
            when (msg.what) {
                MSG_SPAWN -> handleSpawn(msg)
                MSG_SPAWN_DETACHED -> handleSpawnDetached(msg)
                MSG_KILL -> handleKill()
                MSG_OPEN_FD -> handleOpenFd(msg)
                MSG_IS_PID_ALIVE -> handleIsPidAlive(msg)
                MSG_KILL_PID -> handleKillPid(msg)
                MSG_KILL_TASK -> handleKillTask(msg)
                else -> Log.w(TAG, "msg desconocido ${msg.what}")
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        try {
            System.loadLibrary("nanoshell")
            val isolation = NanoshellBridge.workerIsolateProcessGroup()
            if (isolation == 0) {
                Log.i(TAG, "libnanoshell.so cargada y process group aislado")
            } else {
                Log.e(TAG, "no se aisló el process group ($isolation); apagado grupal bloqueado")
            }
        } catch (e: Throwable) {
            Log.e(TAG, "inicialización nativa falló: $e")
        }
    }

    override fun onBind(intent: Intent?): IBinder = Messenger(handler).binder

    private fun handleSpawn(msg: Message) {
        val b = msg.data
        val binaryPath = b.getString("binaryPath") ?: return
        val argv = b.getStringArrayList("argv") ?: arrayListOf()
        val envp = (b.getStringArrayList("envp") ?: arrayListOf()).toTypedArray()
        val ldPreload = b.getString("ldPreload")
        val taskId = b.getString(EXTRA_TASK_ID) ?: "t${UUID.randomUUID()}"
        val dir = b.getString("filesDir") ?: filesDir.absolutePath
        if (!taskId.matches(Regex("[A-Za-z0-9_-]{1,120}"))) return
        val task = ActiveTask()
        if (activeTasks.putIfAbsent(taskId, task) != null) return
        if (!taskSlots.tryAcquire()) {
            activeTasks.remove(taskId, task)
            runCatching { WorkerRootfsPreloader.publishTaskFailure(dir, taskId, 75, "Worker capacity reached") }
            return
        }
        try {
            Thread({
                try {
                    if (!ldPreload.isNullOrEmpty()) WorkerRootfsPreloader.preload(dir)
                    if (task.cancelled) {
                        WorkerRootfsPreloader.publishTaskFailure(dir, taskId, 130, "Task cancelled before execution")
                        return@Thread
                    }
                    val rc = NanoshellBridge.workerSpawn(binaryPath, argv.toTypedArray(), envp, ldPreload, taskId, dir)
                    Log.i(TAG, "task $taskId rc=$rc")
                } catch (e: Throwable) {
                    Log.e(TAG, "spawn $taskId falló: $e")
                    runCatching { WorkerRootfsPreloader.publishTaskFailure(dir, taskId, -1, "Worker execution could not be confirmed") }
                } finally {
                    task.finished.countDown()
                    activeTasks.remove(taskId, task)
                    taskSlots.release()
                }
            }, "worker-task-$taskId").start()
        } catch (_: Throwable) {
            activeTasks.remove(taskId, task)
            taskSlots.release()
            task.finished.countDown()
            WorkerRootfsPreloader.publishTaskFailure(dir, taskId, 75, "Worker thread could not start")
        }
    }

    private fun handleSpawnDetached(msg: Message) {
        WorkerDetachedSpawner.spawn(
            msg = msg,
            defaultDir = filesDir.absolutePath,
            nativeLibDir = applicationInfo.nativeLibraryDir,
            taskSlots = taskSlots,
            sendReply = ::sendReply,
        )
    }

    private fun handleKill() {
        Log.w(TAG, "MSG_KILL recibido — apagando el grupo aislado del worker")
        runCatching { NanoshellBridge.workerKillGroup() }
            .onFailure { Log.e(TAG, "apagado grupal falló", it) }
        stopSelf()
    }

    private fun handleIsPidAlive(msg: Message) {
        val pid = msg.data.getInt("pid", -1)
        val taskId = msg.data.getString(EXTRA_TASK_ID) ?: "alive$pid"
        val alive = pid > 0 && NanoshellBridge.workerIsProcessAlive(pid) == 1
        sendReply(msg.replyTo, taskId) { putBoolean("alive", alive) }
    }

    private fun handleKillPid(msg: Message) {
        val pid = msg.data.getInt("pid", -1)
        val taskId = msg.data.getString(EXTRA_TASK_ID) ?: "kill$pid"
        val rc = NanoshellBridge.workerKillPid(pid)
        sendReply(msg.replyTo, taskId) { putBoolean("killed", rc == 0) }
    }

    private fun handleKillTask(msg: Message) {
        val taskId = msg.data.getString(EXTRA_TASK_ID) ?: return
        val task = activeTasks[taskId]
        WorkerTaskCanceller.cancel(
            msg = msg,
            cancelledFlag = task?.let { { it.cancelled = true } },
            finishedLatch = task?.finished,
            sendReply = ::sendReply,
        )
    }

    private fun handleOpenFd(msg: Message) {
        val b = msg.data
        val uri = b.getString("uri") ?: return
        val taskId = b.getString(EXTRA_TASK_ID) ?: "f${UUID.randomUUID()}"
        val pfd = b.getParcelable<ParcelFileDescriptor>("fd") ?: return
        val replyTo = msg.replyTo
        Thread({
            val fdPath = fdStore.register(uri, pfd)
            sendReply(replyTo, taskId) { putString("fdPath", fdPath) }
        }, "worker-openfd-$taskId").start()
    }

    private fun sendReply(replyTo: Messenger?, taskId: String, fill: Bundle.() -> Unit) {
        val reply = Message.obtain(null, MSG_RESULT)
        reply.data = Bundle().apply {
            putString(EXTRA_TASK_ID, taskId)
            fill()
        }
        try { replyTo?.send(reply) } catch (_: Exception) {}
    }
}
