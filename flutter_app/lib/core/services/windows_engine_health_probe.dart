// windows_engine_health_probe.dart
//
// QUÉ HACE:
// Sondea el motor local por HTTP: `/health` (liveness/servidores compatibles)
// y `/readiness` (nanortime: modelo realmente cargado, `state=MODEL_READY`).
//
// CÓMO FUNCIONA:
// Un `HttpClient` de vida corta por sonda, con timeout de 2 s. Si `/readiness`
// no existe (404), se asume `llama-server`, cuyo `/health` sí refleja la carga
// del modelo. La validación de payloads vive en `engine_liveness_contract`.
//
// POR QUÉ EXISTE:
// `/health` de nanortime responde antes de cargar el GGUF; usarlo como "listo"
// hacía que el chat recibiera 503. Separar las sondas del supervisor también
// mantiene ese archivo por debajo del límite de 199 líneas.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'engine_liveness_contract.dart';

/// Sondas HTTP del motor de inferencia local.
class WindowsEngineHealthProbe {
  const WindowsEngineHealthProbe();

  /// `true` (mapa) si `/health` responde 200 con `{"status":"ok"}`.
  Future<Map<String, Object?>?> liveness(int port) async {
    final res = await _get(port, '/health');
    if (res != null &&
        engineLivenessIsHealthy(statusCode: res.statusCode, body: res.body)) {
      return <String, Object?>{'status': 'ok', 'httpCode': res.statusCode};
    }
    return null;
  }

  /// `true` (mapa) si el modelo está listo para inferir.
  Future<Map<String, Object?>?> readiness(int port) async {
    final ready = await _get(port, '/readiness');
    if (ready != null &&
        engineReadinessIsReady(statusCode: ready.statusCode, body: ready.body)) {
      return <String, Object?>{'status': 'ready', 'httpCode': ready.statusCode};
    }
    // llama-server no publica /readiness; su /health responde 503 mientras
    // carga y 200 cuando está listo. Solo se usa si /readiness no existe.
    if (ready == null || ready.statusCode == 404) {
      final health = await _get(port, '/health');
      if (health != null &&
          health.statusCode == 200 &&
          engineLivenessIsHealthy(statusCode: health.statusCode, body: health.body)) {
        return <String, Object?>{'status': 'ready', 'httpCode': health.statusCode};
      }
    }
    return null;
  }

  Future<({int statusCode, String body})?> _get(int port, String path) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    try {
      final req = await client.getUrl(Uri.parse('http://127.0.0.1:$port$path'));
      final resp = await req.close().timeout(const Duration(seconds: 2));
      final body = await resp
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 2));
      return (statusCode: resp.statusCode, body: body);
    } catch (_) {
      // Motor ausente o puerto cerrado: el caller decide si reintenta.
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
