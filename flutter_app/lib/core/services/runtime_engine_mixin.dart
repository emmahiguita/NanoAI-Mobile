import 'package:flutter/services.dart';
import 'runtime_channels.dart';

/// Control del motor `nanortime` (`EngineSupervisor` en Kotlin) sobre `com.nanoai/engine`.
mixin RuntimeEngineMixin on RuntimeChannelSupport {
  static const _engine = MethodChannel(NanoRuntimeChannels.engine);

  /// Suscribe al push de estados del motor (`engineState`).
  void setEngineStateListener(
    void Function(Map<dynamic, dynamic> state) handler,
  ) {
    _engine.setMethodCallHandler((call) async {
      if (call.method == 'engineState') {
        handler(call.arguments as Map<dynamic, dynamic>? ?? const {});
      }
    });
  }

  void clearEngineStateListener() => _engine.setMethodCallHandler(null);

  /// Arranca el motor (spawn + health poll en el supervisor Kotlin).
  Future<bool> engineStart({int port = 8080, String? modelPath}) async {
    final r = await invokeMapNullable(_engine, 'start', {
      'port': port,
      if (modelPath != null) 'modelPath': modelPath,
    });
    return r?['accepted'] == true;
  }

  /// Snapshot del estado actual del supervisor (sin IO de red).
  Future<Map<dynamic, dynamic>?> engineGetState() =>
      invokeMapNullable(_engine, 'state');

  /// Probe real GET /health desde el lado Kotlin.
  Future<Map<dynamic, dynamic>?> engineHealth() =>
      invokeMapNullable(_engine, 'health');

  /// Kill limpio del motor (SIGTERM → gracia → SIGKILL).
  Future<bool> engineStop() => invokeBool(_engine, 'stop');

  /// DEBUG/TEST: SIGKILL del proceso nanortime para simular un crash real.
  Future<bool> debugKillEngine() => invokeBool(_engine, 'debugKill');

  /// Extrae el PIE del APK a files/nano/engine/nanortime (idempotente).
  Future<Map<dynamic, dynamic>?> engineEnsureExtracted() =>
      invokeMapNullable(_engine, 'ensureExtracted');
}
