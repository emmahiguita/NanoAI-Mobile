import 'dart:async';
import 'dart:io';
import 'shell_env_builder.dart';
import '../utils/security_utils.dart';
import '../../features/terminal/terminal_types.dart';

/// Callback de streaming compatible con [ShellExecutor.stream].
typedef ShellStreamFn = Future<int> Function(
  String command,
  List<String> args, {
  String? workDir,
  Map<String, String>? env,
  void Function(String line)? onOut,
  void Function(String line)? onErr,
  Duration timeout,
  String? trackTag,
});

/// Sanitiza y ejecuta comandos de shell vía `/system/bin/sh -c`.
///
/// Aísla la validación de seguridad (`SecurityUtils.sanitizeCommand`) y la
/// acumulación de salida de `bash` / `bashStream` respecto a [ShellExecutor].
class ShellBashRunner {
  final Future<void> Function() _ensureInitialized;
  final String? Function() _getBaseDir;
  final ShellStreamFn _stream;

  /// Crea el runner de bash conectado al ciclo de vida y streaming de [ShellExecutor].
  const ShellBashRunner({
    required Future<void> Function() ensureInitialized,
    required String? Function() getBaseDir,
    required ShellStreamFn stream,
  })  : _ensureInitialized = ensureInitialized,
        _getBaseDir = getBaseDir,
        _stream = stream;

  /// Ejecuta [command] con [args] acumulando stdout y stderr completos.
  Future<ShellResult> exec(
    String command,
    List<String> args, {
    String? workDir,
    Map<String, String>? env,
  }) async {
    final outBuf = StringBuffer();
    final errBuf = StringBuffer();
    final rc = await _stream(
      command,
      args,
      workDir: workDir,
      env: env,
      onOut: outBuf.writeln,
      onErr: errBuf.writeln,
    );
    return ShellResult(
      stdout: outBuf.toString().trim(),
      stderr: errBuf.toString().trim(),
      exitCode: rc,
    );
  }

  /// Ejecuta [cmd] vía `/system/bin/sh -c` con sanitización y streaming en vivo.
  ///
  /// Retorna `126` si falla la sanitización o `1` si no hay `baseDir`.
  Future<int> bashStream(
    String cmd, {
    Map<String, String>? env,
    void Function(String line)? onOut,
    void Function(String line)? onErr,
    Duration timeout = const Duration(seconds: 120),
  }) async {
    await _ensureInitialized();
    if (_getBaseDir() == null) {
      onErr?.call('bash: sin base dir');
      return 1;
    }

    final String sanitized;
    try {
      sanitized = SecurityUtils.sanitizeCommand(cmd);
    } catch (e) {
      onErr?.call('bash: error de sanitización: $e');
      return 126;
    }

    final shellArgs = Platform.isWindows
        ? <String>['-NoLogo', '-NoProfile', '-Command', sanitized]
        : <String>['-c', sanitized];
    return _stream(
      ShellEnvBuilder.shPath,
      shellArgs,
      env: env,
      onOut: onOut,
      onErr: onErr,
      timeout: timeout,
    );
  }

  /// Ejecuta [cmd] vía `bash -c` acumulando stdout y stderr completos.
  Future<ShellResult> bash(
    String cmd, {
    Map<String, String>? env,
    Duration timeout = const Duration(seconds: 120),
  }) async {
    final outBuf = StringBuffer();
    final errBuf = StringBuffer();
    final rc = await bashStream(
      cmd,
      env: env,
      timeout: timeout,
      onOut: outBuf.writeln,
      onErr: errBuf.writeln,
    );
    return ShellResult(
      stdout: outBuf.toString().trim(),
      stderr: errBuf.toString().trim(),
      exitCode: rc,
    );
  }
}
