package dev.nanoai.mobile

import android.os.Handler
import dev.nanoai.mobile.appfunctions.AppFunctionChannelHandler
import dev.nanoai.mobile.audio.NanoAudioCoreChannel
import dev.nanoai.mobile.backup.WhatsAppBackupChannelHandler
import dev.nanoai.mobile.channels.ChannelNames
import dev.nanoai.mobile.channels.DataStudioChannelHandler
import dev.nanoai.mobile.channels.EngineChannelHandler
import dev.nanoai.mobile.channels.LanguageAssistChannelHandler
import dev.nanoai.mobile.channels.LiteRtChannelHandler
import dev.nanoai.mobile.channels.MediaCaptureChannelHandler
import dev.nanoai.mobile.channels.MnnChannelHandler
import dev.nanoai.mobile.channels.ModelStorageChannelHandler
import dev.nanoai.mobile.channels.NanoFloatingChannel
import dev.nanoai.mobile.channels.NanoNativeAiChannel
import dev.nanoai.mobile.channels.NsdDiscoveryChannelHandler
import dev.nanoai.mobile.channels.PcapdroidChannelHandler
import dev.nanoai.mobile.channels.PdfTextExtractionChannelHandler
import dev.nanoai.mobile.channels.PerformanceChannelHandler
import dev.nanoai.mobile.channels.RootShellChannelHandler
import dev.nanoai.mobile.channels.ShareChannelHandler
import dev.nanoai.mobile.channels.LiveAudioChannelHandler
import dev.nanoai.mobile.channels.SpeechChannelHandler
import dev.nanoai.mobile.channels.SystemInventoryChannelHandler
import dev.nanoai.mobile.channels.TermuxBridgeChannelHandler
import dev.nanoai.mobile.performance.NanoPerformanceEngine
import dev.nanoai.mobile.performance.NanoThermalMonitor
import dev.nanoai.mobile.services.NanoFlutterPanelHost
import dev.nanoai.mobile.services.NanoOverlayBridge
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import kotlinx.coroutines.CoroutineScope

/**
 * Registra canales de inferencia IA (llama/Engine, LiteRT, MNN, ADPF), media, documentos
 * y overlays de Nano Everywhere para mantener [MainActivityChannelRegistry] por debajo de 200 líneas.
 */
internal object MainActivityFeatureChannels {

    /** Contenedor de handlers con ciclo de vida ligado a la Activity. */
    data class FeatureHandles(
        var speech: SpeechChannelHandler? = null,
        var liveAudio: LiveAudioChannelHandler? = null,
        var media: MediaCaptureChannelHandler? = null,
        var performance: PerformanceChannelHandler? = null,
        var liteRt: LiteRtChannelHandler? = null,
        var mnn: MnnChannelHandler? = null,
        var pdfDocs: PdfTextExtractionChannelHandler? = null,
        var pcapdroid: PcapdroidChannelHandler? = null,
        var nsd: NsdDiscoveryChannelHandler? = null,
        var root: RootShellChannelHandler? = null,
        var modelStorage: ModelStorageChannelHandler? = null,
        var languageAssist: LanguageAssistChannelHandler? = null,
        var floating: NanoFloatingChannel? = null,
        var nativeAi: NanoNativeAiChannel? = null,
        var whatsAppBackup: WhatsAppBackupChannelHandler? = null,
        var audioCore: NanoAudioCoreChannel? = null,
        var systemInventory: SystemInventoryChannelHandler? = null,
    ) {
        fun disposeAll() {
            languageAssist?.close(); languageAssist = null
            speech?.close(); speech = null
            liveAudio?.close(); liveAudio = null
            media?.close(); media = null
            floating?.detach(); floating = null
            nativeAi?.detach(); nativeAi = null
            liteRt?.close(); liteRt = null
            mnn?.close(); mnn = null
            pdfDocs?.close(); pdfDocs = null
            pcapdroid?.close(); pcapdroid = null
            nsd?.close(); nsd = null
            root?.close(); root = null
            modelStorage?.close(); modelStorage = null
            performance?.close(); performance = null
            NanoOverlayBridge.detach()
            whatsAppBackup?.unregister(); whatsAppBackup = null
            audioCore?.close(); audioCore = null
            systemInventory?.close(); systemInventory = null
        }
    }

    /** Registra inferencia local, audio, cámara, documentos, almacenamiento y overlays. */
    fun register(
        activity: MainActivity,
        flutterEngine: FlutterEngine,
        runtimeScope: RuntimeScope,
        ioScope: CoroutineScope,
        mainHandler: Handler,
        handles: FeatureHandles,
    ) {
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        val speech = SpeechChannelHandler(activity).also { handles.speech = it }
        MethodChannel(messenger, ChannelNames.SPEECH).setMethodCallHandler(speech)
        EventChannel(messenger, SpeechChannelHandler.PARTIAL_CHANNEL_NAME).setStreamHandler(speech)

        val liveAudio = LiveAudioChannelHandler(activity).also { handles.liveAudio = it }
        MethodChannel(messenger, ChannelNames.LIVE_AUDIO).setMethodCallHandler(liveAudio)
        EventChannel(messenger, LiveAudioChannelHandler.MIC_STREAM_NAME).setStreamHandler(liveAudio)

        val media = MediaCaptureChannelHandler(activity).also { handles.media = it }
        MethodChannel(messenger, ChannelNames.MEDIA_CAPTURE).setMethodCallHandler(media)

        MethodChannel(messenger, ChannelNames.ENGINE).also { ch ->
            EngineChannelHandler(runtimeScope.engineSupervisor, ioScope, mainHandler).also {
                it.attach(ch)
                ch.setMethodCallHandler(it)
            }
        }

        val thermal = NanoThermalMonitor(activity).also { it.start() }
        val perfEngine = NanoPerformanceEngine(activity, thermal)
        val perfHandler = PerformanceChannelHandler(perfEngine, thermal).also { handles.performance = it }
        MethodChannel(messenger, ChannelNames.PERFORMANCE).setMethodCallHandler(perfHandler)
        EventChannel(messenger, PerformanceChannelHandler.THERMAL_STREAM_NAME).setStreamHandler(perfHandler)

        val supervisor = NanoApplication.from(activity).modelRuntimeSupervisor
        val liteRt = LiteRtChannelHandler(activity, ioScope, mainHandler, supervisor, perfEngine, thermal)
            .also { handles.liteRt = it }
        MethodChannel(messenger, LiteRtChannelHandler.METHOD_CHANNEL_NAME).setMethodCallHandler(liteRt)
        EventChannel(messenger, LiteRtChannelHandler.STREAM_CHANNEL_NAME).setStreamHandler(liteRt)

        val mnn = MnnChannelHandler(ioScope, mainHandler).also { handles.mnn = it }
        MethodChannel(messenger, MnnChannelHandler.METHOD_CHANNEL_NAME).setMethodCallHandler(mnn)
        EventChannel(messenger, MnnChannelHandler.STREAM_CHANNEL_NAME).setStreamHandler(mnn)

        MethodChannel(messenger, ChannelNames.SHARE).setMethodCallHandler(ShareChannelHandler(activity))
        handles.pdfDocs?.close()
        handles.pdfDocs = PdfTextExtractionChannelHandler(activity).also { docs ->
            MethodChannel(
                messenger, ChannelNames.PDF_TEXT, StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue(),
            ).setMethodCallHandler(docs)
        }
        handles.systemInventory?.close()
        handles.systemInventory = SystemInventoryChannelHandler(activity).also {
            MethodChannel(messenger, ChannelNames.SYSTEM).setMethodCallHandler(it)
        }
        MethodChannel(
            messenger, ChannelNames.DATA_STUDIO, StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue(),
        ).setMethodCallHandler(DataStudioChannelHandler(activity))
        MethodChannel(messenger, ChannelNames.MODEL_STORAGE).setMethodCallHandler(
            ModelStorageChannelHandler(
                activity = activity,
                ioScope = ioScope,
                mainHandler = mainHandler,
                openFdInWorker = { uri, pfd -> runtimeScope.nativeSupervisor.workerClient()?.openModelFd(uri, pfd) },
            ).also { handles.modelStorage = it },
        )
        MethodChannel(messenger, AppFunctionChannelHandler.CHANNEL_NAME)
            .setMethodCallHandler(AppFunctionChannelHandler(activity))
        MethodChannel(messenger, LanguageAssistChannelHandler.CHANNEL_NAME).setMethodCallHandler(
            LanguageAssistChannelHandler(activity).also { handles.languageAssist = it },
        )

        handles.pcapdroid?.close()
        handles.pcapdroid = PcapdroidChannelHandler(activity).also {
            MethodChannel(messenger, PcapdroidChannelHandler.CHANNEL_NAME).setMethodCallHandler(it)
        }
        handles.nsd?.close()
        handles.nsd = NsdDiscoveryChannelHandler(activity.applicationContext).also {
            MethodChannel(messenger, NsdDiscoveryChannelHandler.CHANNEL_NAME).setMethodCallHandler(it)
        }
        handles.root?.close()
        handles.root = RootShellChannelHandler().also {
            MethodChannel(messenger, RootShellChannelHandler.CHANNEL_NAME).setMethodCallHandler(it)
        }
        MethodChannel(messenger, TermuxBridgeChannelHandler.CHANNEL_NAME)
            .setMethodCallHandler(TermuxBridgeChannelHandler(activity.applicationContext))
        handles.floating = NanoFloatingChannel(activity, messenger)
        handles.nativeAi = NanoNativeAiChannel(activity, messenger)
        NanoOverlayBridge.attach(messenger)
        NanoFlutterPanelHost.register(flutterEngine, activity.applicationContext)
        handles.whatsAppBackup = WhatsAppBackupChannelHandler(
            activity, NanoApplication.from(activity).automationStoreDb,
        ).also { it.register(messenger) }
        handles.audioCore?.close()
        handles.audioCore = NanoAudioCoreChannel(activity.applicationContext, mainHandler)
            .also { it.register(messenger) }
    }
}
