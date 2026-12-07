package dev.nanoai.mobile

import android.app.Application
import android.content.ComponentCallbacks2
import android.content.Context
import android.util.Log
import dev.nanoai.mobile.automation.AutomationStoreDb
import dev.nanoai.mobile.automation.DurableInbox
import dev.nanoai.mobile.runtime.InferenceThermalGuard
import dev.nanoai.mobile.runtime.MnnRuntimeSupervisor
import dev.nanoai.mobile.runtime.NativeMemoryGuard
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

/**
 * WA-PROD-01/02 — scope de Application: el runtime nativo, la cola durable
 * de eventos y el store de estado de automatización dejan de pertenecer a
 * MainActivity. Responde además a `onTrimMemory` liberando pesos ociosos sin
 * interrumpir inferencias activas.
 */
class NanoApplication : Application() {
    private val memoryTrimScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    // Configura guardias térmico y de RAM en Application, incluso sin Activity.
    override fun onCreate() {
        super.onCreate()
        InferenceThermalGuard.configure(this)
        NativeMemoryGuard.configure(this)
    }

    /**
     * Reacciona a presión de memoria del SO descargando únicamente motores JNI
     * ociosos. Nunca cancela una generación en curso ni frena el uso activo.
     */
    @Suppress("DEPRECATION")
    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        val critical = level >= ComponentCallbacks2.TRIM_MEMORY_RUNNING_CRITICAL ||
            level == ComponentCallbacks2.TRIM_MEMORY_COMPLETE
        val lowRamBackground = NativeMemoryGuard.isLowRamDevice(this) &&
            (level >= ComponentCallbacks2.TRIM_MEMORY_UI_HIDDEN ||
                level >= ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW)
        if (!critical && !lowRamBackground) return

        memoryTrimScope.launch {
            val litertFreed = runCatching { modelRuntimeSupervisor.unloadIfIdle() }.getOrDefault(false)
            val mnnFreed = runCatching { MnnRuntimeSupervisor.unloadIfIdle() }.getOrDefault(false)
            if (litertFreed || mnnFreed) {
                Log.i("NanoMemoryTrim", "onTrimMemory($level): litert=$litertFreed mnn=$mnnFreed")
            }
        }
    }

    override fun onLowMemory() {
        super.onLowMemory()
        @Suppress("DEPRECATION")
        onTrimMemory(ComponentCallbacks2.TRIM_MEMORY_COMPLETE)
    }

    val runtimeScope: RuntimeScope by lazy { RuntimeScope(this) }
    val durableInbox: DurableInbox by lazy { DurableInbox(this) }
    val automationStoreDb: AutomationStoreDb by lazy { AutomationStoreDb(this) }
    val modelRuntimeSupervisor: dev.nanoai.mobile.runtime.NanoModelRuntimeSupervisor by lazy {
        dev.nanoai.mobile.runtime.NanoModelRuntimeSupervisor(this)
    }

    companion object {
        fun from(context: Context): NanoApplication =
            context.applicationContext as NanoApplication
    }
}
