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
  static const _workerUnavailableMsg =
      'WorkerUnavailable: el proceso :nanoshell no está disponible '
      '(fork+dlopen in-process deshabilitado en Android 15)';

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
    return result ??
        const ShellResult(
          stdout: '',
          stderr: _workerUnavailableMsg,
          exitCode: -1,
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
    final result = await execRootfsWorker(
      binaryPath,
      args,
      env: env,
      ldPreload: ldPreload,
      timeout: timeout ?? const Duration(seconds: 120),
    );
    return result ??
        const ShellResult(
          stdout: '',
          stderr: _workerUnavailableMsg,
          exitCode: -1,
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
}
