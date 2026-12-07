part of 'runtime_engine.dart';

final Expando<RemoteInferenceConfig> _previousOllamaConfig =
    Expando<RemoteInferenceConfig>('previous-ollama-config');

/// Agrupa refresco, selección remota y liberación del estado del runtime de escritorio.
mixin _RuntimeEngineStateLifecycle on StateNotifier<EngineStatus> {
  NanoRuntimeApi get _api;
  LLMEngineClient get _client;
  ExternalApiInferenceAdapter get externalApi;
  EngineWatchdogCoordinator get _watchdog;
  LiteRtInferenceAdapter get liteRt;
  MnnInferenceAdapter get mnn;
  CactusInferenceAdapter get cactus;
  IosGgufInferenceAdapter get iosGguf;
  RoutedLlmEngineClient get _routedClient;
  bool get _usesLocalRuntime;
  bool get isRemoteInference;
  set _selectedPath(String? value);
  void _removeLifecycleObserver();
  void _setRemoteInference(bool value);
  void _applyStateMap(Map<dynamic, dynamic> map, {bool scheduleRefresh = true});
  Future<bool> _isOnlineWithNativeFallback();

  /// Activa el modelo Ollama del manifiesto seleccionado y restaura el backend anterior al cambiarlo.
  bool get _usesDesktopOllama => _previousOllamaConfig[this] != null;

  /// Comprueba el modelo local antes de recurrir al supervisor GGUF o al endpoint configurado.
  Future<bool> _ensureDesktopOllama(String? modelPath) async {
    final model = DesktopOllamaRuntime.modelNameForPath(modelPath);
    final previous = _previousOllamaConfig[this];
    if (model == null) {
      if (previous != null) {
        externalApi.updateConfig(previous);
        _previousOllamaConfig[this] = null;
        _setRemoteInference(previous.isRemote);
      }
      return false;
    }
    if (externalApi.isEnabled && previous == null) return false;
    try {
      final installed = await DesktopOllamaRuntime.instance.ensureModel(
        modelPath!,
      );
      if (previous == null) _previousOllamaConfig[this] = externalApi.config;
      externalApi.updateConfig(
        RemoteInferenceConfig(
          target: InferenceExecutionTarget.cloudApi,
          serverUrl: DesktopOllamaRuntime.endpoint,
          apiModel: installed,
        ),
      );
      _setRemoteInference(false);
      _selectedPath = modelPath;
      state = state.copyWith(
        phase: EnginePhase.ready,
        modelPath: modelPath,
        clearReason: true,
      );
    } catch (error) {
      state = state.copyWith(
        phase: EnginePhase.failed,
        modelPath: modelPath,
        reason: 'No se pudo preparar Ollama para $model: $error',
      );
    }
    return true;
  }

  /// Aplica la configuración de endpoint y conserva el estado observable del motor.
  void applyRemoteConfig(RemoteInferenceConfig config) {
    if (_usesDesktopOllama) _previousOllamaConfig[this] = null;
    _setRemoteInference(config.isRemote);
    externalApi.updateConfig(config);
    _client.updateEndpoint(
      baseUrl: config.usesRemotePc && config.serverUrl.isNotEmpty
          ? config.serverUrl
          : 'http://127.0.0.1:${state.port}',
      apiKey: config.usesRemotePc && config.apiKey.isNotEmpty
          ? config.apiKey
          : null,
    );
    if (config.usesExternalAdapter) {
      _watchdog.pause();
      state = state.copyWith(
        phase: EnginePhase.ready,
        modelPath: config.virtualModelPath,
        clearReason: true,
      );
    }
  }

  /// Comprueba estado remoto, backend nativo y liveness HTTP sin competir con cargas locales.
  Future<EngineStatus> refresh() async {
    if (externalApi.isEnabled) {
      final ready = await externalApi.isReady();
      return state = ready
          ? state.copyWith(
              phase: EnginePhase.ready,
              modelPath: externalApi.config.virtualModelPath,
              clearReason: true,
            )
          : state.copyWith(
              phase: EnginePhase.degraded,
              reason:
                  'Verifica credenciales de ${externalApi.config.targetLabel}',
            );
    }
    if (_usesLocalRuntime) return state;
    if (isRemoteInference) {
      final snapshot = state;
      final online = await _client.isOnline(
        attempts: 1,
        requestTimeout: const Duration(seconds: 3),
      );
      if (state != snapshot) return state;
      if (!online) {
        return state = snapshot.copyWith(
          phase: EnginePhase.idle,
          reason: 'Servidor PC no responde (${_client.baseUrl})',
        );
      }
      final hasModel = await _client.hasModel();
      if (state != snapshot) return state;
      return state = hasModel
          ? snapshot.copyWith(phase: EnginePhase.ready, clearReason: true)
          : snapshot.copyWith(
              phase: EnginePhase.degraded,
              reason: 'Servidor PC sin modelo cargado',
            );
    }
    final native = await _api.engineGetState();
    if (native != null) _applyStateMap(native, scheduleRefresh: false);
    final snapshot = state;
    if (!snapshot.isLive) return snapshot;
    final online = await _isOnlineWithNativeFallback();
    if (state != snapshot) return state;
    if (!online) {
      return state = snapshot.copyWith(
        phase: EnginePhase.idle,
        reason: '/health no responde',
      );
    }
    final hasModel = await _client.hasModel();
    if (state != snapshot) return state;
    return state = hasModel
        ? snapshot.copyWith(phase: EnginePhase.ready, clearReason: true)
        : snapshot.copyWith(
            phase: EnginePhase.degraded,
            reason: 'servidor vivo, sin modelo cargado',
          );
  }

  /// Actualiza la UI con eventos del supervisor nativo solo cuando ese backend está activo.
  void _onEngineStateEvent(Map<dynamic, dynamic> map) {
    if (!mounted || _usesLocalRuntime || externalApi.isEnabled) return;
    _applyStateMap(map, scheduleRefresh: false);
  }

  /// Libera observers, listeners, adaptadores nativos y conexiones HTTP del runtime.
  @override
  void dispose() {
    _watchdog.dispose();
    _removeLifecycleObserver();
    _api.clearEngineStateListener();
    unawaited(liteRt.release().catchError((Object _) => false));
    unawaited(cactus.release().catchError((Object _) => false));
    unawaited(iosGguf.release().catchError((Object _) => false));
    mnn.dispose();
    _routedClient.dispose();
    super.dispose();
  }
}
