package dev.nanoai.mobile

import android.content.Context
import com.ryanheise.audioservice.AudioServicePlugin
import dev.nanoai.mobile.channels.AutomationStoreChannelHandler
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import io.flutter.plugins.GeneratedPluginRegistrant

/**
 * QUÉ: reserva el motor compartido de UI/audio sin ejecutar Dart prematuramente.
 * CÓMO: publica primero el motor sin plugins, registra el canal SQLite
 * (`com.nanoai/automation_store`) para arranques sin Activity y luego registra
 * los plugins al abrir MainActivity.
 * POR QUÉ: AudioServicePlugin conecta su servicio durante el registro; si el
 * proceso despierta en segundo plano sin Activity, el canal SQLite debe existir
 * para evitar `MissingPluginException` en ticks de automatización.
 */
internal object NanoUiFlutterEngine {
    @Synchronized
    fun reserve(context: Context): FlutterEngine {
        val cache = FlutterEngineCache.getInstance()
        val key = AudioServicePlugin.getFlutterEngineId()
        cache.get(key)?.let { return it }
        val appContext = context.applicationContext
        // false desactiva el registro automático, no la funcionalidad de audio.
        return FlutterEngine(appContext, null, false).also { engine ->
            val messenger = engine.dartExecutor.binaryMessenger
            MethodChannel(
                messenger,
                AutomationStoreChannelHandler.CHANNEL_NAME,
                StandardMethodCodec.INSTANCE,
                messenger.makeBackgroundTaskQueue(),
            ).setMethodCallHandler(AutomationStoreChannelHandler(appContext))
            cache.put(key, engine)
        }
    }

    @Synchronized
    fun obtain(context: Context): FlutterEngine {
        val engine = reserve(context)
        if (!engine.plugins.has(AudioServicePlugin::class.java)) {
            GeneratedPluginRegistrant.registerWith(engine)
        }
        return engine
    }
}
