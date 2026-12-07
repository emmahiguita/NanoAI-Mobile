import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'runtime_channels.dart';

/// Operaciones de rootfs, ejecución en worker `:nanoshell` y escritorio Xvnc
/// sobre el canal `com.nanoai/exec_bin`.
mixin RuntimeExecMixin on RuntimeChannelSupport {
  static const _exec = MethodChannel(NanoRuntimeChannels.execBin);
  static const _runtime = MethodChannel(NanoRuntimeChannels.runtime);

  /// Ruta base del sandbox (`files/nano/` en Android, `%LOCALAPPDATA%\NanoAI` en Windows).
  Future<String?> getFilesDir() async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      final base = Platform.environment['LOCALAPPDATA'] ??
          Platform.environment['HOME'] ??
          Directory.systemTemp.path;
      final dir = Directory('$base${Platform.pathSeparator}NanoAI');
      if (!dir.existsSync()) {
        try {
          dir.createSync(recursive: true);
        } catch (_) {}
      }
      return dir.path;
    }
    try {
      final path = await _exec.invokeMethod<String>('getFilesDir');
      if (path != null && path.isNotEmpty) return path;
    } catch (_) {}
    try {
      return await _runtime.invokeMethod<String>('getFilesDir');
    } catch (e) {
      debugPrint('[runtime] getFilesDir error: $e');
      return null;
    }
  }

  /// Ruta `nativeLibraryDir` de Android para ejecutar binarios (`libproot.so`) bajo W^X.
  Future<String?> getNativeLibDir() async {
    if (!Platform.isAndroid) return null;
    try {
      return await _exec.invokeMethod<String>('getNativeLibDir');
    } catch (_) {
      return null;
    }
  }

  Future<bool> downloadBootstrap(String url) =>
      invokeBool(_exec, 'downloadBootstrap', url);

  /// Extrae un bootstrap zip. Retorna archivos extraídos, -1 en fallo.
  Future<int> extractBootstrap(String zipPath, String destDir) async {
    final resp = await invokeMapNullable(_exec, 'extractBootstrap', {
      'zipPath': zipPath,
      'destDir': destDir,
    });
    return (resp?['filesExtracted'] as num?)?.toInt() ?? -1;
  }

  Future<bool> isBootstrapInstalled(String usrDir) => Platform.isWindows
      ? Future<bool>.value(false)
      : invokeBool(_exec, 'isBootstrapInstalled', usrDir);

  Future<bool> downloadFile(String url, String destPath) =>
      invokeBool(_exec, 'downloadFile', {'url': url, 'destPath': destPath});

  Future<bool> makeExecutable(String path) async {
    if (Platform.isWindows) return File(path).existsSync();
    return invokeBool(_exec, 'makeExecutable', path);
  }

  /// Ejecuta un binario y captura salida completa. Map {rc, out, err} o null.
  Future<Map<dynamic, dynamic>?> probeExec(
    String path,
    List<String> args,
  ) async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      try {
        final res = await Process.run(path, args);
        return <String, Object>{
          'rc': res.exitCode,
          'out': '${res.stdout}',
          'err': '${res.stderr}',
        };
      } catch (_) {
        return null;
      }
    }
    return invokeMapNullable(_exec, 'probeExec', {'path': path, 'args': args});
  }

  /// Spawnea un binario en el proceso `:nanoshell` (sin GPU). Retorna taskId.
  Future<String?> workerSpawn({
    required String binaryPath,
    required List<String> argv,
    Map<String, String>? envp,
    String? ldPreload,
  }) async {
    final resp = await invokeMapNullable(_exec, 'workerSpawn', {
      'binaryPath': binaryPath,
      'argv': argv,
      'envp': envp ?? const {},
      'ldPreload': ldPreload,
    });
    return resp?['taskId'] as String?;
  }

  Future<bool> workerKill() => invokeBool(_exec, 'workerKill');

  /// Termina una tarea específica [taskId] en el worker `:nanoshell`.
  Future<bool> workerKillTask(String taskId) =>
      invokeBool(_exec, 'workerKillTask', taskId);

  Future<bool> installPackages(List<String> packages) async {
    final resp = await invokeMapNullable(_exec, 'installPackages', {
      'packages': packages,
    });
    return resp?['installed'] == true;
  }

  Future<bool> installGraphical() async {
    final resp = await invokeMapNullable(_exec, 'installGraphical', const {});
    return resp?['installed'] == true;
  }

  /// Inicia el escritorio Xvnc (timeout nativo 60s).
  Future<bool> startDesktop({
    String vncPassword = '',
    int? width,
    int? height,
  }) =>
      invokeBool(_exec, 'startDesktop', {
        'vncPassword': vncPassword,
        if (width != null) 'width': width,
        if (height != null) 'height': height,
      });

  /// Solicita permisos de lectura de medios compartidos (Android 13+ / <=32).
  Future<bool> requestStoragePermission() =>
      invokeBool(_exec, 'requestStoragePermission');

  Future<void> stopDesktop() async {
    try {
      await _exec.invokeMethod('stopDesktop', const {});
    } catch (e) {
      debugPrint('[runtime] stopDesktop error: $e');
    }
  }

  /// Lanza una app gráfica del escritorio (allowlist nativa).
  Future<bool> launchApp(String app) =>
      invokeBool(_exec, 'launchApp', {'app': app});

  Future<Map<dynamic, dynamic>?> getDesktopStatus() =>
      invokeMapNullable(_exec, 'getDesktopStatus', const {});
}
