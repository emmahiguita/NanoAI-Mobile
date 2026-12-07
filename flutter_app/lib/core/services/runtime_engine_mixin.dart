import 'dart:io';
import 'package:flutter/services.dart';
import 'runtime_channels.dart';
import 'windows_engine_supervisor.dart';

/// Control del motor `nanortime` (`EngineSupervisor` en Kotlin o `WindowsEngineSupervisor` en PC).
mixin RuntimeEngineMixin on RuntimeChannelSupport {
  static const _engine = MethodChannel(NanoRuntimeChannels.engine);
  static bool get _useDesktopSupervisor =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  /// Suscribe al push de estados del motor (`engineState`).
  void setEngineStateListener(
    void Function(Map<dynamic, dynamic> state) handler,
  ) {
    if (_useDesktopSupervisor) {
      WindowsEngineSupervisor.instance.setListener(handler);
      return;
    }
    _engine.setMethodCallHandler((call) async {
      if (call.method == 'engineState') {
        handler(call.arguments as Map<dynamic, dynamic>? ?? const {});
      }
    });
  }

  void clearEngineStateListener() {
    if (_useDesktopSupervisor) {
      WindowsEngineSupervisor.instance.setListener(null);
      return;
    }
    _engine.setMethodCallHandler(null);
  }

  /// Arranca el motor (spawn + health poll en el supervisor Kotlin o Desktop).
  Future<bool> engineStart({int port = 8080, String? modelPath}) async {
    if (_useDesktopSupervisor) {
      return WindowsEngineSupervisor.instance.start(
        port: port,
        modelPath: modelPath,
      );
    }
    final r = await invokeMapNullable(_engine, 'start', {
      'port': port,
      if (modelPath != null) 'modelPath': modelPath,
    });
    return r?['accepted'] == true;
  }

  /// Snapshot del estado actual del supervisor (sin IO de red).
  Future<Map<dynamic, dynamic>?> engineGetState() async {
    if (_useDesktopSupervisor) {
      return WindowsEngineSupervisor.instance.getState();
    }
    return invokeMapNullable(_engine, 'state');
  }

  /// Probe real GET /health desde el lado nativo o escritorio.
  Future<Map<dynamic, dynamic>?> engineHealth() async {
    if (_useDesktopSupervisor) {
      return WindowsEngineSupervisor.instance.checkHealth();
    }
    return invokeMapNullable(_engine, 'health');
  }

  /// Kill limpio del motor (SIGTERM → gracia → SIGKILL).
  Future<bool> engineStop() async {
    if (_useDesktopSupervisor) {
      return WindowsEngineSupervisor.instance.stop();
    }
    return invokeBool(_engine, 'stop');
  }

  /// DEBUG/TEST: SIGKILL del proceso nanortime para simular un crash real.
  Future<bool> debugKillEngine() async {
    if (_useDesktopSupervisor) {
      return WindowsEngineSupervisor.instance.stop();
    }
    return invokeBool(_engine, 'debugKill');
  }

  /// Extrae el PIE del APK a files/nano/engine/nanortime (idempotente).
  Future<Map<dynamic, dynamic>?> engineEnsureExtracted() async {
    if (_useDesktopSupervisor) {
      return <String, Object>{'extracted': true};
    }
    return invokeMapNullable(_engine, 'ensureExtracted');
  }
}
