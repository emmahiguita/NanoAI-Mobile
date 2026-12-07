part of 'runtime_engine.dart';

// Preserva el supervisor GGUF existente: solo se extrae para mantener responsabilidades y tamaño.
mixin _RuntimeGgufLifecycle on StateNotifier<EngineStatus> {
  NanoRuntimeApi get _api;
  LLMEngineClient get _client;
  IosGgufInferenceAdapter get iosGguf;
  bool get isRemoteInference;
  Future<EngineStatus> refresh();
  Future<EngineStatus> start({
    String? modelPath,
    ModelBackendType? backendType,
  });
  static const startTimeout = RuntimeEngineNotifier.startTimeout;

  /// Arranca el motor (spawn vía supervisor Kotlin o validación de socket PC) y espera hasta un estado terminal.
  Future<EngineStatus> _startGguf({String? modelPath}) async {
    if (isRemoteInference) {
      debugPrint('[engine] Modo remoto PC activo (${_client.baseUrl})');
      state = state.copyWith(
        phase: EnginePhase.starting,
        modelPath: modelPath ?? state.modelPath ?? 'PC Server',
        clearReason: true,
      );
      final online = await _client.isOnline(
        attempts: 2,
        requestTimeout: const Duration(seconds: 4),
      );
      if (!online) {
        state = state.copyWith(
          phase: EnginePhase.failed,
          reason: 'No se pudo conectar al servidor PC (${_client.baseUrl})',
        );
        return state;
      }
      final hasModel = await _client.hasModel();
      state = state.copyWith(
        phase: hasModel ? EnginePhase.ready : EnginePhase.degraded,
        modelPath: modelPath ?? state.modelPath ?? 'PC Remote Model',
        clearReason: true,
      );
      return state;
    }

    if (state.phase == EnginePhase.ready ||
        state.phase == EnginePhase.degraded) {
      if (modelPath == null || state.modelPath == modelPath) return state;
      // QUÉ HACE: deja que Kotlin compare la ruta solicitada con el proceso real.
      // CÓMO FUNCIONA: engineStart es idempotente y el supervisor nativo conoce su ruta.
      // POR QUÉ: un snapshot Ready puede no traer modelPath; detener por caché nula aborta la carga.
    }
    debugPrint('[engine] start() fase=${state.phase.name} model=$modelPath');
    state = state.copyWith(
      phase: EnginePhase.starting,
      modelPath: modelPath ?? state.modelPath,
      clearReason: true,
    );

    final accepted = await _api.engineStart(
      port: state.port,
      modelPath: modelPath,
    );
    if (!accepted) {
      state = state.copyWith(
        phase: EnginePhase.failed,
        reason: 'canal engine rechazó el start',
      );
      return state;
    }

    final deadline = DateTime.now().add(startTimeout);
    while (DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (state.phase != EnginePhase.starting) {
        return state.isLive && !isRemoteInference && modelPath != null
            ? _awaitLocalModelReady()
            : (state.isLive ? refresh() : state);
      }
      final snapshot = await _api.engineGetState();
      if (snapshot != null) {
        final st = snapshot['state'];
        if (st == 'ready') {
          _applyStateMap(snapshot, scheduleRefresh: false);
          return !isRemoteInference && modelPath != null
              ? _awaitLocalModelReady()
              : refresh();
        }
        if (st == 'failed') {
          _applyStateMap(snapshot, scheduleRefresh: false);
          return state;
        }
      }
    }
    state = state.copyWith(
      phase: EnginePhase.failed,
      reason: 'timeout esperando ready (${startTimeout.inSeconds}s)',
    );
    return state;
  }

  /// Garantiza que el motor GGUF esté listo, esperando la carga asíncrona del modelo si aplica.
  Future<bool> _ensureGgufReady({String? modelPath}) async {
    var s = state;
    if ((s.isLive && modelPath != null && s.modelPath != modelPath) ||
        s.phase == EnginePhase.idle ||
        s.phase == EnginePhase.failed) {
      s = await start(modelPath: modelPath);
    } else if (s.phase == EnginePhase.starting) {
      await start(modelPath: modelPath);
      s = state;
    }
    if (s.phase == EnginePhase.degraded &&
        !isRemoteInference &&
        modelPath != null) {
      s = await _awaitLocalModelReady();
    } else if (s.isLive) {
      s = await refresh();
    }
    return s.phase == EnginePhase.ready;
  }

  /// Espera a que `nanortime` termine de cargar el GGUF en segundo plano y actualiza [state].
  Future<EngineStatus> _awaitLocalModelReady() async {
    final result = await _client.awaitModelReady(timeout: startTimeout);
    return state = result.ready
        ? state.copyWith(phase: EnginePhase.ready, clearReason: true)
        : state.copyWith(
            phase: EnginePhase.degraded,
            reason: result.error ?? 'servidor vivo, sin modelo cargado',
          );
  }

  /// Detiene el motor (kill limpio SIGTERM→SIGKILL en el supervisor o reseteo de estado en remoto).
  Future<bool> _stopGguf() async {
    if (isRemoteInference) {
      state = EngineStatus(port: state.port);
      return true;
    }
    if (Platform.isIOS) return iosGguf.release();
    final ok = await _api.engineStop();
    if (ok) state = EngineStatus(port: state.port);
    return ok;
  }

  /// Sondea el motor con reintentos y respaldo de salud nativo.
  /// Implementa el contrato de `_RuntimeEngineStateLifecycle`; se conserva
  /// aunque hoy no tenga llamadas directas en esta capa.
  // ignore: unused_element
  Future<bool> _isOnlineWithNativeFallback() async {
    for (var attempt = 0; attempt < 3; attempt++) {
      if (await _client.isOnline(
        attempts: 1,
        requestTimeout: const Duration(seconds: 2),
      )) {
        return true;
      }
      if (!isRemoteInference) {
        final health = await _api.engineHealth();
        if (health?['status'] == 'ok') return true;
      }
      await Future<void>.delayed(Duration(milliseconds: 350 * (attempt + 1)));
    }
    return false;
  }

  /// Sincroniza el estado y la URL del cliente con el puerto que eligió el supervisor.
  void _applyStateMap(
    Map<dynamic, dynamic> map, {
    bool scheduleRefresh = true,
  }) {
    final port = map['port'];
    if (port is int && port > 0 && port != state.port) {
      state = state.copyWith(port: port);
      if (!isRemoteInference) {
        _client.updateEndpoint(baseUrl: 'http://127.0.0.1:$port');
      }
    }
    final raw = map['state'];
    if (raw is! String) return;
    final pid = map['pid'];
    final reason = map['reason'];
    switch (raw) {
      case 'idle':
        state = EngineStatus(port: state.port);
      case 'starting':
        state = state.copyWith(phase: EnginePhase.starting, clearReason: true);
      case 'ready':
        state = state.copyWith(
          phase: EnginePhase.ready,
          pid: pid is int ? pid : state.pid,
          clearReason: true,
        );
        if (scheduleRefresh) unawaited(refresh());
      case 'failed':
        state = state.copyWith(
          phase: EnginePhase.failed,
          reason: reason is String ? reason : 'fallo del motor',
        );
    }
  }
}
