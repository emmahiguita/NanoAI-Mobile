part of 'routed_llm_engine_client.dart';

/// Resuelve estado y cancelación al adaptador que posee la solicitud activa.
extension _RoutedChannelStatus on RoutedLlmEngineClient {
  /// Consulta readiness del runtime que recibirá la siguiente inferencia.
  Future<bool> _routedIsOnline(int attempts, Duration requestTimeout) {
    if (_usesExternal) return externalApi!.isReady();
    if (useLiteRt()) return liteRt.isReady();
    if (useMnn()) return mnn.isReady();
    if (useCactus()) return cactus.isReady();
    if (useIosGguf()) return iosGguf.isReady();
    return llama.isOnline(attempts: attempts, requestTimeout: requestTimeout);
  }

  /// Responde si el backend seleccionado tiene pesos cargados.
  Future<bool> _routedHasModel() => _usesExternal
      ? externalApi!.isReady()
      : _routedIsOnline(1, const Duration(seconds: 5));

  /// Obtiene métricas HTTP solo de runtimes que exponen ese endpoint.
  Future<RuntimeStatus> _routedGetStatus() {
    if (_usesExternal) {
      return Future.error(LLMEngineException('Motor externo/CLI activo'));
    }
    if (useLiteRt()) {
      return Future.error(LLMEngineException('LiteRT no expone status HTTP'));
    }
    if (useMnn()) {
      return Future.error(LLMEngineException('MNN no expone status HTTP'));
    }
    if (useCactus()) {
      return Future.error(LLMEngineException('Cactus no expone status HTTP'));
    }
    if (useIosGguf()) {
      return Future.error(LLMEngineException('GGUF iOS no expone status HTTP'));
    }
    return llama.getStatus();
  }

  /// Delega la cancelación al adaptador que registró el identificador.
  Future<bool> _routedCancelRequest(String requestId) {
    if (externalApi != null && externalApi!.ownsRequest(requestId)) {
      return externalApi!.cancel(requestId);
    }
    if (liteRt.ownsRequest(requestId)) return liteRt.cancel(requestId);
    if (mnn.ownsRequest(requestId)) return mnn.cancel(requestId);
    if (iosGguf.ownsRequest(requestId)) return iosGguf.cancel(requestId);
    return llama.cancelRequest(requestId);
  }
}
