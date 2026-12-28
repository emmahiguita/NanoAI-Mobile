import 'dart:io';
import 'nano_runtime_api.dart';
import 'shell_env_builder.dart';
import 'worker_task_waiter.dart';
import '../../features/terminal/terminal_types.dart';

/// Ejecuta binarios ELF (Toybox o rootfs Termux) dentro del proceso worker
/// aislado `:nanoshell` (sin GPU).
///
/// En Android 15+, `fork()+dlopen()` en el proceso Flutter principal provoca
/// crashes de CFI shadow (`MapShadow CHECK failed` / SIGSEGV del driver Mali).
/// Delegar al worker mantiene el proceso principal seguro.
class ShellWorkerRunner {
  final ShellEnvBuilder _envBuilder;
  final String? Function() _getBaseDir;
  final String? Function() _getAssetBinDir;

  /// Crea el runner usando [_envBuilder] y getters de rutas activas.
  const ShellWorkerRunner({
    required ShellEnvBuilder envBuilder,
    required String? Function() getBaseDir,
    required String? Function() getAssetBinDir,
  })  : _envBuilder = envBuilder,
        _getBaseDir = getBaseDir,
        _getAssetBinDir = getAssetBinDir;

  /// Verifica si el binario `toybox` fue extraído en el directorio de assets.
  bool isToyboxAvailable() {
    try {
      final assetBinDir = _getAssetBinDir();
      final path = assetBinDir != null ? '$assetBinDir/toybox' : null;
      return path != null && File(path).existsSync();
    } catch (_) {
      return false;
    }
  }

  /// Ejecuta un applet de BusyBox vía `toybox` en el worker `:nanoshell`.
  Future<ShellResult> execBusyBox(
    List<String> args, {
    Map<String, String>? extraEnv,
    Duration? timeout,
  }) async {
    if (args.isEmpty) {
      return const ShellResult(
        stdout: '',
        stderr: 'usage: toybox <applet> [args]',
        exitCode: 1,
      );
    }
    final assetBinDir = _getAssetBinDir();
    final baseDir = _getBaseDir();
    final toyboxPath = assetBinDir != null ? '$assetBinDir/toybox' : null;
    if (toyboxPath == null) {
      return const ShellResult(
        stdout: '',
        stderr: 'WorkerUnavailable: binario toybox no extraído',
        exitCode: -1,
      );
    }

    final env = _envBuilder.buildDefault(baseDir);
    if (extraEnv != null) env.addAll(extraEnv);

    final result = await _spawnAndWait(
      binaryPath: toyboxPath,
      argv: ['toybox', ...args],
      baseDir: baseDir,
      extraEnv: env,
      timeout: timeout ?? const Duration(seconds: 60),
    );
    if (result != null) return result;
    return _execSystemDirect(
      '/system/bin/sh',
      ['-c', _shellJoin(args)],
      baseDir: baseDir,
      timeout: timeout ?? const Duration(seconds: 60),
    );
  }

  /// Ejecuta un binario del rootfs en el worker y retorna error explícito
  /// si el worker no está disponible (sin fallback in-process).
  Future<ShellResult> execRootfs(
    String binaryPath,
    List<String> args, {
    Map<String, String>? env,
    String? ldPreload,
    Duration? timeout,
  }) async {
    if (binaryPath.startsWith('/system/bin/') || binaryPath.startsWith('/system/xbin/')) {
      return _execSystemDirect(
        binaryPath,
        args,
        baseDir: _getBaseDir(),
        timeout: timeout ?? const Duration(seconds: 120),
      );
    }
    final result = await execRootfsWorker(
      binaryPath,
      args,
      env: env,
      ldPreload: ldPreload,
      timeout: timeout ?? const Duration(seconds: 120),
    );
    if (result != null) return result;
    final binName = binaryPath.split('/').last;
    return _execSystemDirect(
      '/system/bin/sh',
      ['-c', _shellJoin([binName, ...args])],
      baseDir: _getBaseDir(),
      timeout: timeout ?? const Duration(seconds: 120),
    );
  }

  /// Ejecuta un binario del rootfs en el worker `:nanoshell`; devuelve `null`
  /// si el worker no responde o no está disponible.
  Future<ShellResult?> execRootfsWorker(
    String binaryPath,
    List<String> args, {
    Map<String, String>? env,
    String? ldPreload,
    Duration timeout = const Duration(seconds: 120),
  }) {
    return _spawnAndWait(
      binaryPath: binaryPath,
      argv: [binaryPath, ...args],
      baseDir: _getBaseDir(),
      extraEnv: env,
      ldPreload: ldPreload,
      timeout: timeout,
    );
  }

  Future<ShellResult?> _spawnAndWait({
    required String binaryPath,
    required List<String> argv,
    required String? baseDir,
    Map<String, String>? extraEnv,
    String? ldPreload,
    required Duration timeout,
  }) async {
    try {
      final effectiveEnv = _envBuilder.buildForWorker(
        baseDir: baseDir,
        extraEnv: extraEnv,
        ldPreload: ldPreload,
      );
      final taskId = await NanoRuntimeApi.instance.workerSpawn(
        binaryPath: binaryPath,
        argv: argv,
        envp: effectiveEnv,
        ldPreload: ldPreload,
      );
      if (taskId == null) return null;
      return WorkerTaskWaiter.waitAndCollect(
        baseDir: baseDir ?? ShellEnvBuilder.fallbackBaseDir,
        taskId: taskId,
        timeout: timeout,
      );
    } catch (_) {
      return null;
    }
  }

  static String _shellJoin(List<String> parts) {
    if (parts.length >= 2 && (parts[0] == 'sh' || parts[0] == 'bash') && parts[1] == '-c') {
      return parts.sublist(2).join(' ');
    }
    return parts.map((a) => "'${a.replaceAll("'", "'\\''")}'").join(' ');
  }

  /// Ejecuta binarios del sistema (`/system/bin/*`) directo vía `Process.run` (sin `dlopen` ni W^X).
  Future<ShellResult> _execSystemDirect(
    String executable,
    List<String> args, {
    required String? baseDir,
    required Duration timeout,
  }) async {
    try {
      final workDir = (baseDir != null && Directory(baseDir).existsSync()) ? baseDir : null;
      final res = await Process.run(
        executable,
        args,
        workingDirectory: workDir,
      ).timeout(timeout);
      return ShellResult(
        stdout: res.stdout.toString(),
        stderr: res.stderr.toString(),
        exitCode: res.exitCode,
      );
    } catch (e) {
      return ShellResult(stdout: '', stderr: 'ShellFallbackError: $e', exitCode: -1);
    }
  }
}
