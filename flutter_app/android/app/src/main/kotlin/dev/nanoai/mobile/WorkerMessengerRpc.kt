package dev.nanoai.mobile

import android.os.Bundle
import android.os.Handler
import android.os.HandlerThread
import android.os.Message
import android.os.Messenger
import android.util.Log
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference

/**
 * QUÉ HACE:
 * Ejecuta llamadas síncronas petición/respuesta sobre Binder [Messenger] hacia
 * el proceso `:nanoshell` con timeout acotado y limpieza determinista del hilo.
 *
 * CÓMO FUNCIONA:
 * Crea un [HandlerThread] temporal para recibir [NanoshellWorkerService.MSG_RESULT]
 * filtrado por `taskId`, bloquea en un [CountDownLatch] hasta [timeoutSeconds] y
 * garantiza `quitSafely()` en `finally`.
 *
 * POR QUÉ:
 * Elimina ~220 líneas de código repetido entre `spawnDetached`, `isPidAlive`,
 * `killPid`, `killTask` y `openModelFd` (DRY + SRP).
 */
internal object WorkerMessengerRpc {
    private const val TAG = "nanoshell-client"

    fun <T> call(
        messenger: Messenger,
        what: Int,
        taskId: String,
        threadName: String,
        timeoutSeconds: Long,
        fillArgs: Bundle.() -> Unit,
        extractResult: (Bundle) -> T,
    ): T? {
        var replyThread: HandlerThread? = null
        return try {
            val resultRef = AtomicReference<T?>(null)
            val latch = CountDownLatch(1)
            replyThread = HandlerThread(threadName).apply { start() }

            val msg = Message.obtain(null, what)
            msg.data = Bundle().apply {
                putString(NanoshellWorkerService.EXTRA_TASK_ID, taskId)
                fillArgs()
            }
            msg.replyTo = Messenger(object : Handler(replyThread.looper) {
                override fun handleMessage(reply: Message) {
                    if (reply.data.getString(NanoshellWorkerService.EXTRA_TASK_ID) == taskId) {
                        resultRef.set(extractResult(reply.data))
                        latch.countDown()
                    }
                }
            })
            messenger.send(msg)

            if (!latch.await(timeoutSeconds, TimeUnit.SECONDS)) {
                Log.e(TAG, "RPC timeout what=$what taskId=$taskId")
                null
            } else {
                resultRef.get()
            }
        } catch (e: Exception) {
            Log.e(TAG, "RPC fallo what=$what taskId=$taskId: $e")
            null
        } finally {
            runCatching { replyThread?.quitSafely() }
        }
    }
}
