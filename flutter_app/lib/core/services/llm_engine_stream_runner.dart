import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'llm_engine_models.dart';
import 'llm_engine_timings.dart';

/// Ejecuta una petición SSE (`POST /completion` con `stream: true`) y emite
/// tokens incrementales y heartbeats hacia un [StreamController].
///
/// Responsabilidad única (SRP): gestionar el ciclo de vida de la conexión SSE,
/// parsear frames `data: {...}` y cerrar `controller` y `client` en `finally`.
class LlmEngineStreamRunner {
  const LlmEngineStreamRunner();

  Future<void> run({
    required http.Client client,
    required StreamController<LLMStreamToken> controller,
    required String baseUrl,
    required Map<String, String> authHeaders,
    required Duration timeout,
    required String prompt,
    required double temperature,
    required double topP,
    required int maxTokens,
    required VoidCallback onStart,
    required VoidCallback onFinish,
    String? sessionId,
    String? context,
    List<Map<String, String>>? history,
    String? requestId,
  }) async {
    onStart();
    try {
      debugPrint(
        '[llm] startStreamRequest sessionId=${sessionId ?? ''} '
        'prompt_len=${prompt.length} context_len=${context?.length ?? 0} '
        'history_turns=${history?.length ?? 0}',
      );
      final request = http.Request('POST', Uri.parse('$baseUrl/completion'));
      request.headers['Content-Type'] = 'application/json';
      request.headers.addAll(authHeaders);
      request.body = buildCompletionPayload(
        prompt: prompt,
        maxTokens: maxTokens,
        temperature: temperature,
        topP: topP,
        stream: true,
        requestId: requestId,
        sessionId: sessionId,
        context: context,
        history: history,
      );

      final streamedResponse = await client.send(request).timeout(timeout);
      if (streamedResponse.statusCode != 200) {
        final body = await streamedResponse.stream.bytesToString();
        debugPrint('[llm] stream HTTP ${streamedResponse.statusCode}: $body');
        if (!controller.isClosed) {
          controller.addError(
            LLMEngineException('HTTP ${streamedResponse.statusCode}: $body'),
          );
        }
        return;
      }

      debugPrint('[llm] stream connection established, reading SSE');
      final lines = streamedResponse.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter());

      var tokenCount = 0;
      await for (final line in lines) {
        if (controller.isClosed) break;
        if (line.isEmpty || !line.startsWith('data: ')) continue;
        final token = _parseSseLine(line.substring(6));
        if (token == null) continue;

        if (!controller.isClosed) {
          controller.add(token);
          tokenCount++;
          if (tokenCount % 10 == 0) {
            debugPrint('[llm] streaming... tokens: $tokenCount');
          }
        }
        if (token.stop) {
          debugPrint('[llm] stream complete: $tokenCount tokens, tps=${token.tps}');
          break;
        }
      }
    } on TimeoutException catch (e) {
      debugPrint('[llm] stream timeout: $e');
      if (!controller.isClosed) {
        controller.addError(
          LLMEngineException('Timeout al generar la respuesta streaming'),
        );
      }
    } on http.ClientException catch (e) {
      debugPrint('[llm] stream connection error: ${e.message}');
      if (!controller.isClosed) {
        controller.addError(
          LLMEngineException('No se pudo contactar al motor: ${e.message}'),
        );
      }
    } catch (e) {
      debugPrint('[llm] stream unexpected error: $e');
      if (!controller.isClosed) {
        controller.addError(LLMEngineException('Error inesperado: $e'));
      }
    } finally {
      onFinish();
      if (!controller.isClosed) await controller.close();
      client.close();
      debugPrint('[llm] stream resources cleaned up');
    }
  }

  LLMStreamToken? _parseSseLine(String jsonStr) {
    try {
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      final content = map['content'] as String? ?? '';
      final stop = map['stop'] as bool? ?? false;
      final timings = stop ? extractTimingsMap(map) : null;
      final tps = stop ? extractTpsFromTimings(timings) : null;
      final phase = map['heartbeat'] == true ? map['phase'] as String? : null;
      return LLMStreamToken(
        content: content,
        stop: stop,
        tps: tps,
        timings: timings,
        phase: phase,
      );
    } on FormatException catch (e) {
      debugPrint('[llm] sse line malformed ($e)');
      return null;
    }
  }
}
