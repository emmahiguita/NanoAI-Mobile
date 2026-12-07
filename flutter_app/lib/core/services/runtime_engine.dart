// Dueño único de los motores de inferencia: GGUF (supervisor/HTTP), LiteRT (JNI),
// MNN (JNI), Antigravity CLI (agy) y API Cloud / Servidor PC (< 199 líneas).
library;

import 'dart:async';
import 'dart:ffi' as ffi;
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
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
import 'ios_gguf_inference_adapter.dart';
import 'mnn_inference_adapter.dart';
import 'nano_runtime_api.dart';
import 'remote_inference_config.dart';
import 'routed_llm_engine_client.dart';
import 'desktop_ollama_runtime.dart';
export 'engine_status.dart';
part 'runtime_gguf_lifecycle.dart';
part 'runtime_local_lifecycle.dart';
part 'runtime_local_lifecycle_support.dart';
part 'runtime_ios_gguf_lifecycle.dart';
part 'runtime_engine_lifecycle.part.dart';

/// En Android de 32 bits no hay binarios LiteRT/MNN/Cactus; evita invocar JNI inexistente.
bool get _is32BitNative {
  final abi = ffi.Abi.current();
  return abi == ffi.Abi.androidArm || abi == ffi.Abi.androidIA32;
}

class RuntimeEngineNotifier extends StateNotifier<EngineStatus>
    with
        WidgetsBindingObserver,
        _RuntimeGgufLifecycle,
        _RuntimeLocalLifecycle,
        _RuntimeEngineStateLifecycle {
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
  @override
  final IosGgufInferenceAdapter iosGguf = IosGgufInferenceAdapter();
  @override
  bool get _usesLocalRuntime =>
      _usesLiteRt ||
      _usesMnn ||
      _usesCactus ||
      (Platform.isIOS && _usesGguf && iosGguf.isConfigured);
  @override
  final ExternalApiInferenceAdapter externalApi = ExternalApiInferenceAdapter();
  @override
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
  static const Duration startTimeout = Duration(minutes: 5);

  RuntimeEngineNotifier(this._api, {int port = 8080, Ref? ref})
    : _client = LLMEngineClient(baseUrl: 'http://127.0.0.1:$port'),
      super(EngineStatus(port: port)) {
    _routedClient = RoutedLlmEngineClient(
      llama: _client,
      liteRt: liteRt,
      mnn: mnn,
      cactus: cactus,
      iosGguf: iosGguf,
      externalApi: externalApi,
      useLiteRt: () => !_is32BitNative && !externalApi.isEnabled && _usesLiteRt,
      useMnn: () => !_is32BitNative && !externalApi.isEnabled && _usesMnn,
      useCactus: () => !_is32BitNative && !externalApi.isEnabled && _usesCactus,
      useIosGguf: () => Platform.isIOS && !externalApi.isEnabled && _usesGguf,
      useExternalApi: () => externalApi.isEnabled,
    );
    _watchdog = EngineWatchdogCoordinator(
      api: _api,
      client: _client,
      getStatus: () => state,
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
        remoteInferenceConfigProvider,
        (_, next) => applyRemoteConfig(next),
      );
      applyRemoteConfig(ref.read(remoteInferenceConfigProvider));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !_usesLocalRuntime &&
        !externalApi.isEnabled) {
      unawaited(_watchdog.healthTick());
    }
  }

  /// Permite que el mixin de estado retire este observer durante dispose.
  @override
  void _removeLifecycleObserver() =>
      WidgetsBinding.instance.removeObserver(this);

  /// Mantiene sincronizado el flag de inferencia remota con la opción activa.
  @override
  void _setRemoteInference(bool value) => _isRemoteInference = value;

  LLMEngineClient get client => _routedClient;

  /// Devuelve la ruta real de Ollama seleccionada o la ruta/endpoint del backend activo.
  String? get currentModelPath => _usesDesktopOllama
      ? _selectedPath
      : (externalApi.isEnabled
            ? externalApi.config.virtualModelPath
            : (_selectedPath ?? state.modelPath));
  ModelBackendType get currentBackendType => _selectedBackend;
  EnginePhase get phase => state.phase;
  bool get isLive => externalApi.isEnabled || state.isLive;
  String? get reason => state.reason;

  /// Garantiza que el backend seleccionado esté listo para inferencia antes de enviar un turno.
  /// Enruta a LiteRT/MNN o al supervisor GGUF (`_ensureGgufReady`) sin mezclar runtimes locales.
  Future<bool> ensureReady({
    String? modelPath,
    ModelBackendType? backendType,
  }) async {
    if (await _ensureDesktopOllama(modelPath)) {
      return state.phase == EnginePhase.ready;
    }
    if (externalApi.isEnabled) {
      return (await refresh()).phase == EnginePhase.ready;
    }
    final target =
        backendType ??
        (modelPath == null
            ? _selectedBackend
            : NeuralCatalog.backendForPath(modelPath));
    if (_is32BitNative && target != ModelBackendType.gguf) {
      // Sin binarios locales para 32 bits: usa nube/remoto si está configurado.
      return (await refresh()).phase == EnginePhase.ready;
    }
    if (target != ModelBackendType.gguf) {
      return (await start(modelPath: modelPath, backendType: target)).phase ==
          EnginePhase.ready;
    }
    if (Platform.isIOS) {
      if (iosGguf.isConfigured && iosGguf.modelPath == modelPath) {
        return iosGguf.isReady();
      }
      return (await start(modelPath: modelPath, backendType: target)).phase ==
          EnginePhase.ready;
    }
    return _ensureGgufReady(modelPath: modelPath);
  }
}

final runtimeEngineProvider =
    StateNotifierProvider<RuntimeEngineNotifier, EngineStatus>(
      (ref) => RuntimeEngineNotifier(NanoRuntimeApi.instance, ref: ref),
    );
