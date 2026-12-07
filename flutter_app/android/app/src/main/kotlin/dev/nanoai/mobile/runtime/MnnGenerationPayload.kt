package dev.nanoai.mobile.runtime

import io.flutter.plugin.common.MethodCall
import org.json.JSONObject
import java.io.File

/**
 * QUÉ HACE: Serializa el historial de conversación y decodifica las métricas JSON de
 * inferencia MNN, además de consultar `MemAvailable` en `/proc/meminfo`.
 *
 * CÓMO FUNCIONA: Filtra roles válidos (`user`/`assistant`) con delimitadores `\u0001` y
 * `\u0002`, acota hiperparámetros de generación y transforma la salida JSON nativa en
 * un mapa tipado para Flutter.
 *
 * POR QUÉ EXISTE: Separa el formateo de payloads JNI y la lectura de memoria del
 * control de leases y concurrencia en [MnnRuntimeSupervisor].
 */
internal object MnnGenerationPayload {

    /** Codifica los turnos de historial en el formato compacto esperado por `MnnNative`. */
    fun encodeHistory(rawHistory: List<*>?): String {
        val builder = StringBuilder()
        (rawHistory ?: emptyList<Any?>()).forEach { row ->
            val turn = row as? Map<*, *> ?: return@forEach
            val role = (turn["role"] as? String)
                ?.takeIf { it == "user" || it == "assistant" } ?: return@forEach
            builder.append(role)
                .append('\u0001')
                .append((turn["content"] as? String) ?: "")
                .append('\u0002')
        }
        return builder.toString()
    }

    /** Extrae parámetros acotados de [call] y decodifica el JSON de telemetría MNN. */
    fun parseMetrics(rawJson: String): Map<String, Any> {
        val json = JSONObject(rawJson)
        return mapOf(
            "ttft_ms" to json.optLong("ttft_ms"),
            "cache_reused" to json.optBoolean("cache_reused"),
            "prefill_tokens" to json.optInt("prefill_tokens"),
            "decode_tok_s" to json.optDouble("decode_tok_s"),
            "prefill_ms" to json.optLong("prefill_ms"),
            "generated_tokens" to json.optInt("generated_tokens"),
        )
    }

    /** Lee `MemAvailable` (en KiB) desde `/proc/meminfo` para decidir descarga preventiva. */
    fun readAvailableMemKb(): Long? = runCatching {
        File("/proc/meminfo").useLines { lines ->
            lines.firstOrNull { it.startsWith("MemAvailable:") }
                ?.substringAfter(':')
                ?.trim()
                ?.substringBefore(' ')
                ?.toLongOrNull()
        }
    }.getOrNull()

    fun maxTokens(call: MethodCall): Int = (call.argument<Int>("maxTokens") ?: 256).coerceIn(1, 2048)
    fun temperature(call: MethodCall): Double = (call.argument<Double>("temperature") ?: 0.7).coerceIn(0.05, 1.5)
    fun topP(call: MethodCall): Double = (call.argument<Double>("topP") ?: 0.9).coerceIn(0.1, 1.0)
}
