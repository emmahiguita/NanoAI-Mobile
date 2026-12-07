import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'runtime_channels.dart';
import 'windows_pty_backend.dart';

/// Primitivas PTY (`com.nanoai/pty`) y métricas de dispositivo (`com.nanoai/device_metrics`).
mixin RuntimePtyMetricsMixin on RuntimeChannelSupport {
  static const _pty = MethodChannel(NanoRuntimeChannels.pty);
  static const _metrics = MethodChannel(NanoRuntimeChannels.deviceMetrics);
  static bool get _useDesktopPty =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  Future<num?> ptySpawn({
    required List<String> argv,
    Map<String, String>? envp,
    String? ldPreload,
    int rows = 24,
    int cols = 80,
  }) async {
    if (_useDesktopPty) {
      return WindowsPtyBackend.instance.spawn(argv: argv, envp: envp);
    }
    try {
      return await _pty.invokeMethod<num?>('ptySpawn', {
        'argv': argv,
        'envp': envp ?? const {},
        'ldPreload': ldPreload,
        'rows': rows,
        'cols': cols,
      });
    } catch (e) {
      debugPrint('[runtime] ptySpawn error: $e');
      return null;
    }
  }

  Future<int> ptyWrite(int id, Uint8List data) async {
    if (_useDesktopPty) return WindowsPtyBackend.instance.write(id, data);
    try {
      return await _pty.invokeMethod<int>('ptyWrite', {
            'id': id,
            'data': data,
          }) ??
          0;
    } catch (e) {
      debugPrint('[runtime] ptyWrite error: $e');
      return 0;
    }
  }

  Future<Uint8List?> ptyRead(int id, {int maxBytes = 4096}) async {
    if (_useDesktopPty) {
      return WindowsPtyBackend.instance.read(id, maxBytes: maxBytes);
    }
    try {
      return await _pty.invokeMethod<Uint8List?>('ptyRead', {
        'id': id,
        'maxBytes': maxBytes,
      });
    } catch (e) {
      debugPrint('[runtime] ptyRead error: $e');
      return null;
    }
  }

  Future<void> ptyResize(int id, int rows, int cols) async {
    if (_useDesktopPty) return;
    try {
      await _pty.invokeMethod('ptyResize', {
        'id': id,
        'rows': rows,
        'cols': cols,
      });
    } catch (e) {
      debugPrint('[runtime] ptyResize error: $e');
    }
  }

  Future<void> ptyKill(int id, {int signal = 2}) async {
    if (_useDesktopPty) {
      WindowsPtyBackend.instance.kill(id);
      return;
    }
    try {
      await _pty.invokeMethod('ptyKill', {'id': id, 'signal': signal});
    } catch (e) {
      debugPrint('[runtime] ptyKill error: $e');
    }
  }

  Future<void> ptyClose(int id) async {
    if (_useDesktopPty) {
      WindowsPtyBackend.instance.close(id);
      return;
    }
    try {
      await _pty.invokeMethod('ptyClose', {'id': id});
    } catch (e) {
      debugPrint('[runtime] ptyClose error: $e');
    }
  }

  Future<int?> ptyGetPid(int id) async {
    if (_useDesktopPty) return WindowsPtyBackend.instance.getPid(id);
    try {
      return await _pty.invokeMethod<int>('ptyGetPid', {'id': id});
    } catch (e) {
      debugPrint('[runtime] ptyGetPid error: $e');
      return null;
    }
  }

  Future<int> ptyIsAlive(int id) async {
    if (_useDesktopPty) return WindowsPtyBackend.instance.isAlive(id);
    try {
      return await _pty.invokeMethod<int>('ptyIsAlive', {'id': id}) ?? 1;
    } catch (e) {
      debugPrint('[runtime] ptyIsAlive error: $e');
      // Fallo = asumir vivo para no cerrar la sesión por un error transitorio.
      return 1;
    }
  }

  Future<Map<dynamic, dynamic>?> getMetrics() async {
    if (_useDesktopPty) return WindowsPtyBackend.instance.getMetrics();
    return invokeMapNullable(_metrics, 'getMetrics');
  }

  Future<Map<dynamic, dynamic>?> getDeviceIdentity() async {
    if (_useDesktopPty) return WindowsPtyBackend.instance.getDeviceIdentity();
    return invokeMapNullable(_metrics, 'getDeviceIdentity');
  }
}
