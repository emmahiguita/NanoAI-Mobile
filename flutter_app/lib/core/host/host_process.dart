import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Resultado acotado de un proceso del host.
class HostProcessResult {
  const HostProcessResult({
    required this.exitCode,
    required this.stdout,
    required this.stderr,
    required this.duration,
    required this.timedOut,
  });

  final int exitCode;
  final String stdout;
  final String stderr;
  final Duration duration;
  final bool timedOut;

  bool get ok => exitCode == 0 && !timedOut;
}

/// Ejecuta procesos del sistema anfitrión de forma acotada y cancelable.
///
/// **QUÉ HACE:** Centraliza `Process.start` para Windows, Linux y macOS con
/// timeout, salida limitada y resolución de shell por plataforma.
/// **CÓMO FUNCIONA:** Nunca usa `runInShell` implícito: el llamador elige
/// `shell: true` para comandos compuestos, que se ejecutan con PowerShell o bash.
/// **POR QUÉ:** El agente de escritorio necesita una única frontera auditable.
class HostProcess {
  const HostProcess({this.maxOutputBytes = 256 * 1024});

  final int maxOutputBytes;

  /// Ejecuta un binario con argumentos explícitos.
  Future<HostProcessResult> run(
    String executable,
    List<String> arguments, {
    String? cwd,
    Map<String, String>? environment,
    Duration timeout = const Duration(seconds: 30),
    bool shell = false,
  }) async {
    final (command, args) = _resolve(executable, arguments, shell: shell);
    final started = DateTime.now();
    final stopwatch = Stopwatch()..start();
    Process process;
    try {
      process = await Process.start(
        command,
        args,
        workingDirectory: cwd,
        environment: environment,
        runInShell: false,
        includeParentEnvironment: true,
      );
    } on ProcessException catch (error) {
      return HostProcessResult(
        exitCode: -1,
        stdout: '',
        stderr: error.message,
        duration: stopwatch.elapsed,
        timedOut: false,
      );
    }

    final out = _BoundedBuffer(maxOutputBytes);
    final err = _BoundedBuffer(maxOutputBytes);
    final outSub = process.stdout.transform(utf8.decoder).listen(out.add);
    final errSub = process.stderr.transform(utf8.decoder).listen(err.add);

    var timedOut = false;
    var exitCode = -1;
    try {
      exitCode = await process.exitCode.timeout(timeout);
    } on TimeoutException {
      timedOut = true;
      try {
        process.kill();
      } catch (_) {}
      exitCode = await process.exitCode.timeout(
        const Duration(seconds: 2),
        onTimeout: () => -1,
      );
    } finally {
      await outSub.cancel();
      await errSub.cancel();
      stopwatch.stop();
    }

    return HostProcessResult(
      exitCode: exitCode,
      stdout: out.value,
      stderr: err.value,
      duration: DateTime.now().difference(started),
      timedOut: timedOut,
    );
  }

  /// Busca un ejecutable en PATH y devuelve su ruta real o null.
  Future<String?> which(String executable) async {
    if (executable.trim().isEmpty) return null;
    final finder = Platform.isWindows ? 'where' : 'which';
    final result = await run(finder, [executable], timeout: const Duration(seconds: 5));
    if (!result.ok) return null;
    for (final line in result.stdout.split('\n')) {
      final value = line.trim();
      if (value.isEmpty) continue;
      if (Platform.isWindows || File(value).existsSync()) return value;
    }
    return result.stdout.trim().isEmpty ? null : result.stdout.trim();
  }

  (String, List<String>) _resolve(
    String executable,
    List<String> arguments, {
    required bool shell,
  }) {
    if (!shell) return (executable, arguments);
    if (Platform.isWindows) {
      return (
        'powershell.exe',
        [
          '-NoLogo',
          '-NoProfile',
          '-NonInteractive',
          '-ExecutionPolicy',
          'Bypass',
          '-Command',
          executable,
        ],
      );
    }
    final bash = File('/bin/bash');
    return (bash.existsSync() ? '/bin/bash' : '/bin/sh', ['-lc', executable]);
  }
}

/// Acumula texto hasta un máximo y marca el recorte.
class _BoundedBuffer {
  _BoundedBuffer(this.maxBytes);

  final int maxBytes;
  final StringBuffer _buffer = StringBuffer();
  var _length = 0;
  var _truncated = false;

  void add(String chunk) {
    if (_length >= maxBytes) {
      _truncated = true;
      return;
    }
    final remaining = maxBytes - _length;
    final value = chunk.length <= remaining ? chunk : chunk.substring(0, remaining);
    _buffer.write(value);
    _length += value.length;
    if (value.length < chunk.length) _truncated = true;
  }

  String get value => _truncated ? '${_buffer.toString()}\n[recortado]' : _buffer.toString();
}
