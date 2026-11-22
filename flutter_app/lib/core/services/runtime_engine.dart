// Dueño único de los motores de inferencia: GGUF (supervisor/HTTP), LiteRT (JNI),
// MNN (JNI), Antigravity CLI (agy) y API Cloud / Servidor PC (< 199 líneas).
library;

import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/catalog_models.dart';
import 'cactus_inference_adapter.dart';
import 'engine_status.dart';
import 'engine_watchdog_coordinator.dart';
import 'execution_budget.dart';
import 'external_api_inference_adapter.dart';
import 'litert_inference_adapter.dart';
import 'llm_engine_client.dart';
import 'mnn_inference_adapter.dart';
import 'nano_runtime_api.dart';
import 'remote_inference_config.dart';
import 'routed_llm_engine_client.dart';
export 'engine_status.dart';
part 'runtime_gguf_lifecycle.dart';
part 'runtime_local_lifecycle.dart';

class RuntimeEngineNotifier extends StateNotifier<EngineStatus>
    with WidgetsBindingObserver, _RuntimeGgufLifecycle, _RuntimeLocalLifecycle {
  @override
  final NanoRuntimeApi _api;
  @override
  final LLMEngineClient _client;
  @override
  final LiteRtInferenceAdapter liteRt = LiteRtInferenceAdapter();
  @override
  final MnnInferenceAdapter mnn = MnnInferenceAdapter();
  @override
  final CactusInferenceAdapter cactus = CactusInferenceAdapter();
  final ExternalApiInferenceAdapter externalApi = ExternalApiInferenceAdapter();
  late final RoutedLlmEngineClient _routedClient;
  @override
  String? _selectedPath;
  @override
  ModelBackendType _selectedBackend = ModelBackendType.gguf;
  @override
  Future<void> _lifecycleTail = Future<void>.value();
  @override
  late final EngineWatchdogCoordinator _watchdog;
  bool _isRemoteInference = false;
  @override
  bool get isRemoteInference => _isRemoteInference;

  static const Duration startTimeout = Duration(seconds: 45);

  RuntimeEngineNotifier(this._api, {int port = 8080, Ref? ref})
    : _client = LLMEngineClient(baseUrl: 'http://127.0.0.1:$port'),
      super(EngineStatus(port: port)) {
    _routedClient = RoutedLlmEngineClient(
      llama: _client, liteRt: liteRt, mnn: mnn, cactus: cactus, externalApi: externalApi,
      useLiteRt: () => !externalApi.isEnabled && _usesLiteRt,
      useMnn: () => !externalApi.isEnabled && _usesMnn,
      useCactus: () => !externalApi.isEnabled && _usesCactus,
      useExternalApi: () => externalApi.isEnabled,
    );
    _watchdog = EngineWatchdogCoordinator(
      api: _api, client: _client, getStatus: () => state,
      onStart: ({modelPath}) => (_usesLocalRuntime || externalApi.isEnabled)
          ? Future.value(state)
          : start(modelPath: modelPath),
      onStop: () => (_usesLocalRuntime || externalApi.isEnabled)
          ? Future.value(false)
          : stop(),
      onStatusUpdate: (s) {
        if (!_usesLocalRuntime && !externalApi.isEnabled) state = s;
      },
    );
    _api.setEngineStateListener(_onEngineStateEvent);
    WidgetsBinding.instance.addObserver(this);
    _watchdog.pause();
    if (ref != null) {
      ref.listen<RemoteInferenceConfig>(
        remoteInferenceConfigProvider, (_, next) => applyRemoteConfig(next),
      );
      applyRemoteConfig(ref.read(remoteInferenceConfigProvider));
    }
  }

  void applyRemoteConfig(RemoteInferenceConfig config) {
    _isRemoteInference = config.isRemote;
    externalApi.updateConfig(config);
    _client.updateEndpoint(
      baseUrl: config.usesRemotePc && config.serverUrl.isNotEmpty
          ? config.serverUrl
          : 'http://127.0.0.1:${state.port}',
      apiKey: config.usesRemotePc && config.apiKey.isNotEmpty ? config.apiKey : null,
    );
    if (config.usesExternalAdapter) {
      _watchdog.pause();
      state = state.copyWith(
        phase: EnginePhase.ready, modelPath: config.virtualModelPath, clearReason: true,
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_usesLocalRuntime && !externalApi.isEnabled) {
      unawaited(_watchdog.healthTick());
    }
  }

  LLMEngineClient get client => _routedClient;
  String? get currentModelPath => externalApi.isEnabled
      ? externalApi.config.virtualModelPath
      : (_selectedPath ?? state.modelPath);
  ModelBackendType get currentBackendType => _selectedBackend;
  EnginePhase get phase => state.phase;
  bool get isLive => externalApi.isEnabled || state.isLive;
  String? get reason => state.reason;

  @override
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
              reason: 'Verifica credenciales de ${externalApi.config.targetLabel}',
            );
    }
    if (_usesLocalRuntime) return state;
    if (isRemoteInference) {
      final s = state;
      final online = await _client.isOnline(
        attempts: 1, requestTimeout: const Duration(seconds: 3),
      );
      if (state != s) return state;
      if (!online) {
        return state = s.copyWith(
          phase: EnginePhase.idle, reason: 'Servidor PC no responde (${_client.baseUrl})',
        );
      }
      final hasModel = await _client.hasModel();
      if (state != s) return state;
      return state = hasModel
          ? s.copyWith(phase: EnginePhase.ready, clearReason: true)
          : s.copyWith(phase: EnginePhase.degraded, reason: 'Servidor PC sin modelo cargado');
    }
    final snapshot = await _api.engineGetState();
    if (snapshot != null) _applyStateMap(snapshot, scheduleRefresh: false);
    final s = state;
    if (!s.isLive) return s;
    final online = await _isOnlineWithNativeFallback();
    if (state != s) return state;
    if (!online) return state = s.copyWith(phase: EnginePhase.idle, reason: '/health no responde');
    final hasModel = await _client.hasModel();
    if (state != s) return state;
    return state = hasModel
        ? s.copyWith(phase: EnginePhase.ready, clearReason: true)
        : s.copyWith(phase: EnginePhase.degraded, reason: 'servidor vivo, sin modelo cargado');
  }

  /// Garantiza que el backend seleccionado esté listo para inferencia antes de enviar un turno.
  /// Enruta a LiteRT/MNN o al supervisor GGUF (`_ensureGgufReady`) sin mezclar runtimes locales.
  Future<bool> ensureReady({String? modelPath, ModelBackendType? backendType}) async {
    if (externalApi.isEnabled) return (await refresh()).phase == EnginePhase.ready;
    final target = backendType ??
        (modelPath == null ? _selectedBackend : NeuralCatalog.backendForPath(modelPath));
    if (target != ModelBackendType.gguf) {
      return (await start(modelPath: modelPath, backendType: target)).phase == EnginePhase.ready;
    }
    return _ensureGgufReady(modelPath: modelPath);
  }

  void _onEngineStateEvent(Map<dynamic, dynamic> map) {
    if (!mounted || _usesLocalRuntime || externalApi.isEnabled) return;
    _applyStateMap(map, scheduleRefresh: false);
  }

  @override
  void dispose() {
    _watchdog.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _api.clearEngineStateListener();
    unawaited(liteRt.release().catchError((Object _) => false));
    unawaited(cactus.release().catchError((Object _) => false));
    mnn.dispose();
    _routedClient.dispose();
    super.dispose();
  }
}

final runtimeEngineProvider = StateNotifierProvider<RuntimeEngineNotifier, EngineStatus>(
  (ref) => RuntimeEngineNotifier(NanoRuntimeApi.instance, ref: ref),
);
