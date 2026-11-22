package dev.nanoai.mobile

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Messenger
import android.util.Log
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * QUÉ HACE:
 * Administra el enlace Binder ([ServiceConnection]) hacia [NanoshellWorkerService],
 * reconexión automática con backoff y espera pasiva mediante [CountDownLatch].
 *
 * CÓMO FUNCIONA:
 * Se enlaza al iniciar, expone [connectedMessenger] para esperar conexión sin polling
 * y limpia callbacks/bindings de forma determinista en [shutdown].
 *
 * POR QUÉ:
 * Separa el ciclo de vida del servicio Android de las operaciones RPC en [WorkerClient]
 * cumpliendo SRP y la regla estricta `< 200` líneas.
 */
internal class WorkerBinderConnection(private val ctx: Context) {
    companion object {
        private const val TAG = "nanoshell-client"
        private const val CONNECT_TIMEOUT_MS = 8_000L
        private const val REBIND_INITIAL_DELAY_MS = 1_000L
        private const val REBIND_INTERVAL_MS = 3_000L
    }

    private var bound = false
    @Volatile var messenger: Messenger? = null
        private set
    @Volatile var shuttingDown = false
        private set
    @Volatile private var connectLatch = CountDownLatch(1)
    private val mainHandler = Handler(Looper.getMainLooper())

    private val rebindRunnable = object : Runnable {
        override fun run() {
            if (shuttingDown) return
            if (messenger == null) {
                Log.w(TAG, "reintentando bind del worker :nanoshell")
                bind()
                mainHandler.postDelayed(this, REBIND_INTERVAL_MS)
            }
        }
    }

    private val connection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, service: IBinder?) {
            messenger = Messenger(service)
            bound = true
            connectLatch.countDown()
            mainHandler.removeCallbacks(rebindRunnable)
            Log.i(TAG, "worker conectado")
        }

        override fun onServiceDisconnected(name: ComponentName?) {
            bound = false
            messenger = null
            if (connectLatch.count == 0L) connectLatch = CountDownLatch(1)
            Log.w(TAG, "worker desconectado — reintentando bind en ${REBIND_INITIAL_DELAY_MS}ms")
            if (!shuttingDown) {
                mainHandler.removeCallbacks(rebindRunnable)
                mainHandler.postDelayed(rebindRunnable, REBIND_INITIAL_DELAY_MS)
            }
        }

        override fun onBindingDied(name: ComponentName?) {
            bound = false
            messenger = null
            if (connectLatch.count == 0L) connectLatch = CountDownLatch(1)
            Log.w(TAG, "worker binding died — rebinding")
            unbind()
            if (!shuttingDown) {
                mainHandler.removeCallbacks(rebindRunnable)
                mainHandler.post(rebindRunnable)
            }
        }
    }

    init { bind() }

    fun bind() {
        if (shuttingDown) return
        runCatching {
            ctx.bindService(Intent(ctx, NanoshellWorkerService::class.java), connection, Context.BIND_AUTO_CREATE)
        }.onFailure { Log.e(TAG, "bind fallo: $it") }
    }

    fun connectedMessenger(op: String): Messenger? {
        if (shuttingDown) return null
        if (messenger == null) {
            runCatching { connectLatch.await(CONNECT_TIMEOUT_MS, TimeUnit.MILLISECONDS) }
        }
        val m = if (!shuttingDown) messenger else null
        if (m == null && !shuttingDown) {
            Log.e(TAG, "$op abortado: worker :nanoshell no conectó a tiempo")
        }
        return m
    }

    fun invalidateAndRebind() {
        messenger = null
        bound = false
        if (connectLatch.count == 0L) connectLatch = CountDownLatch(1)
        mainHandler.post { bind() }
    }

    @Synchronized
    fun markShuttingDown(onBeforeUnbind: () -> Unit) {
        if (shuttingDown && messenger == null && !bound) return
        shuttingDown = true
        connectLatch.countDown()
        mainHandler.removeCallbacks(rebindRunnable)
        onBeforeUnbind()
        unbind()
    }

    @Synchronized
    fun unbind() {
        if (bound) runCatching { ctx.unbindService(connection) }
        bound = false
        messenger = null
    }
}
