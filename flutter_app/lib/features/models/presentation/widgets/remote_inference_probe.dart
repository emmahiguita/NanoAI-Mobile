// remote_inference_probe.dart — Sonda de conectividad para Antigravity CLI, API Cloud y Servidor PC (< 195 líneas).
library;

import '../../../../core/services/external_api_inference_adapter.dart';
import '../../../../core/services/llm_engine_client.dart';
import '../../../../core/services/remote_inference_config.dart';

/// Ejecuta una prueba real de disponibilidad sobre Antigravity CLI, API Cloud o Servidor PC.
Future<(bool ok, String message)> probeRemoteInferenceTarget({
  required InferenceExecutionTarget target,
  required String url,
  required String apiKey,
  required String apiModel,
}) async {
  try {
    if (target == InferenceExecutionTarget.antigravityCli ||
        target == InferenceExecutionTarget.cloudApi) {
      final adapter = ExternalApiInferenceAdapter()
        ..updateConfig(
          RemoteInferenceConfig(
            target: target,
            serverUrl: url,
            apiKey: apiKey,
            apiModel: apiModel,
          ),
        );
      final ready = await adapter.isReady();
      return (
        ready,
        ready
            ? (target == InferenceExecutionTarget.antigravityCli
                  ? '¡Antigravity CLI (agy) detectado y listo en :nanoshell!'
                  : '¡Configuración de API Cloud lista!')
            : 'Verifica la clave o disponibilidad del binario agy.',
      );
    }
    final testClient = LLMEngineClient(
      baseUrl: url,
      apiKey: apiKey.isEmpty ? null : apiKey,
    );
    try {
      final online = await testClient.isOnline(
        attempts: 2,
        requestTimeout: const Duration(seconds: 4),
      );
      return (
        online,
        online ? '¡Conectado a $url!' : 'No se pudo conectar a $url.',
      );
    } finally {
      testClient.dispose();
    }
  } catch (e) {
    return (false, 'Error: $e');
  }
}
