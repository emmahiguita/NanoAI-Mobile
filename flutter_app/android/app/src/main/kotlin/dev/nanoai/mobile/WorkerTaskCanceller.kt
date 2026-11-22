package dev.nanoai.mobile

import android.os.Bundle
import android.os.Message
import android.os.Messenger
import android.os.SystemClock
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * QUÉ HACE:
 * Coordina la cancelación asíncrona de una tarea activa en `:nanoshell` con confirmación.
 *
 * CÓMO FUNCIONA:
 * Marca la tarea como cancelada, reintenta `NanoshellBridge.workerKillTask` hasta que
 * el hilo trabajador libere su [CountDownLatch] o venza el límite de 2.4 s, y responde
 * por [Messenger].
 *
 * POR QUÉ:
 * Separa la lógica de cancelación por SRP y mantiene `NanoshellWorkerService.kt` < 200 líneas.
 */
internal object WorkerTaskCanceller {
    fun cancel(
        msg: Message,
        cancelledFlag: (() -> Unit)?,
        finishedLatch: CountDownLatch?,
        sendReply: (Messenger?, String, Bundle.() -> Unit) -> Unit,
    ) {
        val taskId = msg.data.getString(NanoshellWorkerService.EXTRA_TASK_ID) ?: return
        val replyTo = msg.replyTo ?: return
        cancelledFlag?.invoke()
        Thread({
            var confirmed = false
            runCatching {
                val deadline = SystemClock.elapsedRealtime() + 2400
                do {
                    if (finishedLatch?.count == 0L) {
                        confirmed = true
                        break
                    }
                    val rc = NanoshellBridge.workerKillTask(taskId)
                    if (finishedLatch == null) {
                        confirmed = rc > 0
                        break
                    }
                    if (finishedLatch.await(30, TimeUnit.MILLISECONDS)) {
                        confirmed = true
                        break
                    }
                } while (SystemClock.elapsedRealtime() < deadline)
            }
            sendReply(replyTo, taskId) { putBoolean("killed", confirmed) }
        }, "worker-cancel-$taskId").start()
    }
}
