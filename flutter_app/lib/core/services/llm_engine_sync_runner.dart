import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../features/automation/engine/model/inference_telemetry.dart'
    show InferenceTelemetry;
import 'execution_budget.dart';
import 'llm_engine_models.dart';
import 'llm_engine_timings.dart';

/// Ejecuta peticiones síncronas (`POST /completion` con `stream: false`) y
/// cancelaciones cooperativas (`POST /cancel`) contra el servidor local `nanortime`.
///
/// Responsabilidad única (SRP): gestionar el ciclo de vida de un turno no-stream,
/// su telemetría en [InferenceTelemetry] y la cancelación ante timeout o corte.
class LlmEngineSyncRunner {
  const LlmEngineSyncRunner();

  Future<LLMResult> generate({
    required http.Client client,
    required String baseUrl,
    required Map<String, String> authHeaders,
    required Duration defaultTimeout,
    required String prompt,
    required double temperature,
    required int maxTokens,
    required String effectiveRequestId,
    String? sessionId,
    String? context,
    List<Map<String, String>>? history,
    Duration? requestTimeout,
    int? queuedAtMs,
  }) async {
    final detachBudget = ExecutionBudget.current?.register(() {
      unawaited(
        cancelRequest(
          client: client,
          baseUrl: baseUrl,
          authHeaders: authHeaders,
          requestId: effectiveRequestId,
        ),
      );
    });
    final body = buildCompletionPayload(
      prompt: prompt,
      maxTokens: maxTokens,
      temperature: temperature,
      stream: false,
      stopTokens: const [
        '<|im_end|>',
        '<|endoftext|>',
        '<|im_start|>',
        '<｜end of sentence｜>',
        '<｜end▁of▁sentence｜>',
      ],
      requestId: effectiveRequestId,
      sessionId: sessionId,
      context: context,
      history: history,
    );

    InferenceTelemetry.begin(
      conversationId: sessionId ?? '',
      requestId: effectiveRequestId,
      promptChars: prompt.length,
      historyEntries: history?.length ?? 0,
      queuedAtMs: queuedAtMs ?? DateTime.now().millisecondsSinceEpoch,
    );
    try {
      final response = await client
          .post(
            Uri.parse('$baseUrl/completion'),
            headers: {'Content-Type': 'application/json', ...authHeaders},
            body: body,
          )
          .timeout(requestTimeout ?? defaultTimeout);
      if (response.statusCode != 200) {
        throw LLMEngineException('HTTP ${response.statusCode}: ${response.body}');
      }
      final map = jsonDecode(response.body) as Map<String, dynamic>;
      if (map['stopped_limit'] == true ||
          map['stop_type'] == 'limit' ||
          map['finish_reason'] == 'length') {
        throw LLMEngineException('La generación alcanzó el límite de tokens');
      }
      final text = (map['content'] as String? ?? '').trim();
      final timingsMap = extractTimingsMap(map);
      final tps = extractTpsFromTimings(timingsMap);
      InferenceTelemetry.complete(
        requestId: effectiveRequestId,
        prefillMs: extractTimingInt(timingsMap, const ['prefill_ms', 'prompt_ms', 'ttft_ms']),
        decodeMs: extractTimingInt(timingsMap, const ['decode_ms', 'predicted_ms']),
        generatedTokens: extractTimingInt(
          timingsMap,
          const ['predicted_n', 'tokens_predicted', 'n_predict_out'],
        ),
      );
      return LLMResult(text: text, tps: tps, timings: timingsMap);
    } on TimeoutException {
      InferenceTelemetry.markDiscarded(effectiveRequestId);
      await cancelRequest(
        client: client,
        baseUrl: baseUrl,
        authHeaders: authHeaders,
        requestId: effectiveRequestId,
      );
      throw LLMEngineException('Timeout al generar la respuesta');
    } on http.ClientException catch (error) {
      InferenceTelemetry.markDiscarded(effectiveRequestId);
      await cancelRequest(
        client: client,
        baseUrl: baseUrl,
        authHeaders: authHeaders,
        requestId: effectiveRequestId,
      );
      throw LLMEngineException('No se pudo contactar al motor: ${error.message}');
    } on FormatException catch (error) {
      InferenceTelemetry.markDiscarded(effectiveRequestId);
      throw LLMEngineException('Respuesta inválida del motor: ${error.message}');
    } on LLMEngineException {
      InferenceTelemetry.markDiscarded(effectiveRequestId);
      rethrow;
    } finally {
      detachBudget?.call();
    }
  }

  /// Cancela de forma cooperativa una generación activa vía `POST /cancel`.
  Future<bool> cancelRequest({
    required http.Client client,
    required String baseUrl,
    required Map<String, String> authHeaders,
    required String requestId,
  }) async {
    InferenceTelemetry.markCancelRequested(requestId);
    try {
      final r = await client
          .post(
            Uri.parse('$baseUrl/cancel'),
            headers: {'Content-Type': 'application/json', ...authHeaders},
            body: jsonEncode({'request_id': requestId}),
          )
          .timeout(const Duration(seconds: 5));
      final ok = r.statusCode == 200;
      debugPrint('[llm] cancel $requestId -> HTTP ${r.statusCode}');
      InferenceTelemetry.markCancelCompleted(requestId);
      return ok;
    } catch (e) {
      debugPrint('[llm] cancel falló (el cierre de socket sigue como fallback): $e');
      return false;
    }
  }
}
