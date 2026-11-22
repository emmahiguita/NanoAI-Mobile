import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'llm_engine_models.dart';

/// Sondas de salud, carga de modelo, telemetría `/api/status` y viabilidad `/api/viability`.
///
/// Responsabilidad única (SRP): consultar el estado del servidor `nanortime` sin
/// acoplarse a la lógica de inferencia ni al streaming SSE.
class LlmEngineHealthProbe {
  const LlmEngineHealthProbe();

  /// Comprueba `GET /health` con reintentos de backoff lineal mientras abre el puerto.
  Future<bool> isOnline({
    required http.Client client,
    required String baseUrl,
    required Map<String, String> authHeaders,
    int attempts = 5,
    Duration requestTimeout = const Duration(seconds: 5),
  }) async {
    final attemptCount = attempts.clamp(1, 20);
    for (var i = 0; i < attemptCount; i++) {
      try {
        final r = await client
            .get(Uri.parse('$baseUrl/health'), headers: authHeaders)
            .timeout(requestTimeout);
        if (r.statusCode == 200) {
          if (r.body.contains('"status":"ok"')) return true;
          debugPrint('[llm] health check response inválido: ${r.body}');
          return false;
        }
        debugPrint('[llm] health check HTTP ${r.statusCode}');
        return false;
      } catch (e) {
        if (i == attemptCount - 1) {
          debugPrint(
            '[llm] health check failed después de $attemptCount intentos: $e',
          );
          return false;
        }
        await Future<void>.delayed(Duration(milliseconds: 500 * (i + 1)));
      }
    }
    return false;
  }

  /// Comprueba `GET /api/status` para distinguir servidor vivo sin GGUF de modelo cargado.
  Future<bool> hasModel({
    required http.Client client,
    required String baseUrl,
    required Map<String, String> authHeaders,
  }) async {
    try {
      final r = await client
          .get(Uri.parse('$baseUrl/api/status'), headers: authHeaders)
          .timeout(const Duration(seconds: 3));
      final decoded = jsonDecode(r.body);
      final status = decoded is Map ? decoded : const <String, dynamic>{};
      final loaded = r.statusCode == 200 && status['model_loaded'] == true;
      if (!loaded) {
        final state = status['state'] ?? status['status'] ?? 'unknown';
        final cause = status['reason'] ?? status['error'] ?? 'model_loaded=false';
        final detail = cause.toString().replaceAll(RegExp(r'[\r\n]+'), ' ');
        debugPrint(
          '[llm] readiness=false http=${r.statusCode} state=$state '
          'cause=${detail.length <= 240 ? detail : detail.substring(0, 240)}',
        );
      }
      return loaded;
    } catch (error) {
      debugPrint('[llm] readiness request failed: ${error.runtimeType}');
      return false;
    }
  }

  /// Espera a que `GET /api/status` confirme `model_loaded: true` mientras `loading: true`.
  ///
  /// Conecta el arranque asíncrono de `nanortime-cli` (socket abierto antes de cargar el GGUF)
  /// con `_RuntimeGgufLifecycle`, evitando falsos `degraded` en modelos pesados.
  Future<({bool ready, String? error})> awaitModelReady({
    required http.Client client,
    required String baseUrl,
    required Map<String, String> authHeaders,
    Duration timeout = const Duration(seconds: 45),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      try {
        final r = await client
            .get(Uri.parse('$baseUrl/api/status'), headers: authHeaders)
            .timeout(const Duration(seconds: 3));
        final decoded = jsonDecode(r.body);
        final status = decoded is Map ? decoded : const <String, dynamic>{};
        if (r.statusCode == 200 && status['model_loaded'] == true) {
          return (ready: true, error: null);
        }
        final stateName = status['status']?.toString();
        final isLoading = status['loading'] == true || stateName == 'loading';
        if (!isLoading) {
          final cause = status['error'] ?? status['reason'] ?? 'servidor vivo, sin modelo cargado';
          return (ready: false, error: cause.toString());
        }
      } catch (error) {
        debugPrint('[llm] awaitModelReady poll failed: ${error.runtimeType}');
      }
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
    return (ready: false, error: 'timeout cargando modelo GGUF (${timeout.inSeconds}s)');
  }

  /// Obtiene la telemetría completa del OS y viabilidad desde `GET /api/status`.
  Future<RuntimeStatus> getStatus({
    required http.Client client,
    required String baseUrl,
    required Map<String, String> authHeaders,
  }) async {
    final r = await client
        .get(Uri.parse('$baseUrl/api/status'), headers: authHeaders)
        .timeout(const Duration(seconds: 5));
    if (r.statusCode != 200) {
      throw LLMEngineException('HTTP ${r.statusCode}: ${r.body}');
    }
    return RuntimeStatus.fromJson(jsonDecode(r.body) as Map<String, dynamic>);
  }

  /// Solicita el veredicto autoritativo del RuntimePlanner en `POST /api/viability`.
  Future<ViabilityStatus> assessModelViability({
    required http.Client client,
    required String baseUrl,
    required Map<String, String> authHeaders,
    required int modelSizeBytes,
  }) async {
    if (modelSizeBytes <= 0) {
      throw LLMEngineException('modelSizeBytes debe ser mayor que cero');
    }
    final r = await client
        .post(
          Uri.parse('$baseUrl/api/viability'),
          headers: {'Content-Type': 'application/json', ...authHeaders},
          body: jsonEncode({'model_size_bytes': modelSizeBytes}),
        )
        .timeout(const Duration(seconds: 5));
    if (r.statusCode != 200) {
      throw LLMEngineException('HTTP ${r.statusCode}: ${r.body}');
    }
    return ViabilityStatus.fromJson(jsonDecode(r.body) as Map<String, dynamic>);
  }
}
