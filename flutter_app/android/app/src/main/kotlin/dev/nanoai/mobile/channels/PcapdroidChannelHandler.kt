package dev.nanoai.mobile.channels

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * QUÉ HACE: Controla PCAPdroid con su API oficial (`CaptureCtrl`) para captura en vivo
 * del propio dispositivo, sin root y sin API key.
 *
 * CÓMO FUNCIONA: Lanza start/stop/get_status con `startActivityForResult` (PCAPdroid
 * muestra su diálogo de consentimiento) y pide el tráfico por UDP exporter hacia
 * 127.0.0.1. Nano escucha en Dart y escribe el `.pcap`.
 *
 * POR QUÉ EXISTE: Reutiliza el motor `VpnService` probado de PCAPdroid en vez de
 * duplicarlo, manteniendo el consentimiento humano como requisito.
 */
class PcapdroidChannelHandler(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "dev.nanoai.mobile/pcapdroid"
        private const val PKG = "com.emanuelef.remote_capture"
        private const val CTRL = "com.emanuelef.remote_capture.activities.CaptureCtrl"
        private const val REQ_CONTROL = 7711

        /** Única orden viva; PCAPdroid devuelve su resultado por ActivityResult. */
        private var pending: MethodChannel.Result? = null

        /** Resuelve la orden pendiente desde `MainActivity.onActivityResult`. */
        fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
            if (requestCode != REQ_CONTROL) return false
            val result = pending ?: return true
            pending = null
            result.success(
                mapOf(
                    "ok" to (resultCode == Activity.RESULT_OK),
                    "running" to data?.takeIf { it.hasExtra("running") }?.getBooleanExtra("running", false),
                    "versionName" to data?.getStringExtra("version_name"),
                    "versionCode" to (data?.getIntExtra("version_code", 0) ?: 0),
                    "bytesSent" to (data?.getLongExtra("bytes_sent", 0L) ?: 0L),
                    "bytesRcvd" to (data?.getLongExtra("bytes_rcvd", 0L) ?: 0L),
                    "bytesDumped" to (data?.getLongExtra("bytes_dumped", 0L) ?: 0L),
                    "pktsSent" to (data?.getIntExtra("pkts_sent", 0) ?: 0),
                    "pktsRcvd" to (data?.getIntExtra("pkts_rcvd", 0) ?: 0),
                ),
            )
            return true
        }
    }

    /** Evita dejar una llamada Dart colgada si la Activity muere antes del resultado. */
    fun close() {
        pending?.error("activity_destroyed", "Activity destruida antes de responder PCAPdroid", null)
        pending = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isInstalled" -> result.success(isInstalled())
            "start" -> launch(
                result = result,
                action = "start",
                port = call.argument<Int>("port") ?: 5123,
                appFilter = call.argument<String>("appFilter"),
                dumpExtensions = call.argument<Boolean>("dumpExtensions") ?: true,
                blockQuic = call.argument<Boolean>("blockQuic") ?: false,
                pcapngFormat = call.argument<Boolean>("pcapngFormat") ?: false,
            )
            "stop" -> launch(result, "stop", null, null)
            "status" -> launch(result, "get_status", null, null)
            "open" -> result.success(openApp())
            else -> result.notImplemented()
        }
    }

    /** Lanza CaptureCtrl; en `start` configura UDP exporter, dump_extensions y block_quic. */
    private fun launch(
        result: MethodChannel.Result,
        action: String,
        port: Int?,
        appFilter: String?,
        dumpExtensions: Boolean = true,
        blockQuic: Boolean = false,
        pcapngFormat: Boolean = false,
    ) {
        if (!isInstalled()) {
            result.error("PCAPDROID_MISSING", "PCAPdroid no está instalado", null)
            return
        }
        if (pending != null) {
            result.error("PCAPDROID_BUSY", "Otra orden de PCAPdroid sigue abierta", null)
            return
        }
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setClassName(PKG, CTRL)
            putExtra("action", action)
            if (action == "start") {
                putExtra("pcap_dump_mode", "udp_exporter")
                putExtra("pcapng_format", pcapngFormat)
                putExtra("dump_extensions", dumpExtensions)
                if (blockQuic) putExtra("block_quic", true)
                putExtra("collector_host", "127.0.0.1")
                // Alias para PCAPdroid < v92, que solo entendía este nombre.
                putExtra("collector_ip_address", "127.0.0.1")
                putExtra("collector_port", port ?: 5123)
                appFilter?.trim()?.takeIf { it.isNotEmpty() }?.let {
                    putExtra("app_filter", it)
                }
            }
        }
        pending = result
        try {
            activity.startActivityForResult(intent, REQ_CONTROL)
        } catch (e: Exception) {
            pending = null
            result.error("PCAPDROID_LAUNCH", e.message ?: "No se pudo abrir PCAPdroid", null)
        }
    }

    private fun isInstalled(): Boolean = try {
        activity.packageManager.getPackageInfo(PKG, 0)
        true
    } catch (_: PackageManager.NameNotFoundException) {
        false
    }

    private fun openApp(): Boolean = try {
        val intent = activity.packageManager.getLaunchIntentForPackage(PKG) ?: return false
        activity.startActivity(intent)
        true
    } catch (_: Exception) {
        false
    }
}
