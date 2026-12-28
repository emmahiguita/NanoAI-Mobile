import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'terminal_types.dart';

part 'real_fs_host_resolver.part.dart';

/// Ejecutor de binarios y shell reales del sistema anfitrión (Windows/Linux/macOS).
///
/// Qué hace: lanza procesos reales del host (PowerShell/CMD o `/bin/sh`) dentro del
/// sandbox y transmite stdout/stderr en tiempo real con timeout y limpieza segura.
/// Cómo funciona: delega detección de binarios en `real_fs_host_resolver.part.dart`,
/// decodifica salidas con `Utf8Decoder(allowMalformed: true)` y escala `SIGTERM -> SIGKILL`
/// sin timers huérfanos.
/// Por qué existe: garantiza ejecución real en PC sin caer al intérprete sandbox de iOS
/// ni dejar procesos zombis (< 150 líneas).
class RealFsHostRunner {
  /// Shell real del host (`powershell`/`cmd` en Windows, `sh` en Unix). Null en Android/iOS.
  static final String? hostSh = _RealFsHostResolver._findHostSh();

  static final Map<String, bool> _binCache = {};
  static bool? _haveBusybox;

  Process? _activeProcess;

  bool get hasRealShell => hostSh != null;

  /// Resuelve el binario nativo del host (o `busybox` en Unix si existe).
  Future<String?> resolveBinary(String name) => _resolveBinaryImpl(name);

  /// Ejecuta un binario del host (o applet de busybox) dentro de [workDir].
  Future<void> runBinary({
    required String bin,
    required String name,
    required List<String> args,
    required String workDir,
    required Map<String, String> env,
    required void Function(String, Ln) out,
  }) async {
    await _startAndPump(
      executable: bin,
      arguments: bin == 'busybox' ? [name, ...args] : args,
      errorPrefix: name,
      workDir: workDir,
      env: env,
      out: out,
    );
  }

  /// Ejecuta una línea completa de shell real del host (PowerShell/CMD o `sh -c`).
  Future<void> runShell({
    required String cmd,
    required String workDir,
    required Map<String, String> env,
    required void Function(String, Ln) out,
  }) async {
    final sh = hostSh;
    if (sh == null) {
      out('sh: no disponible en este host', Ln.stderr);
      return;
    }
    final isCmd = Platform.isWindows && sh.toLowerCase().endsWith('cmd.exe');
    final args = Platform.isWindows
        ? (isCmd ? ['/c', cmd] : ['-NoProfile', '-Command', cmd])
        : ['-c', cmd];
    await _startAndPump(
      executable: sh,
      arguments: args,
      errorPrefix: Platform.isWindows ? 'shell' : 'sh',
      workDir: workDir,
      env: env,
      out: out,
    );
  }

  /// Termina de inmediato cualquier proceso activo.
  void killActiveProcess() {
    try {
      _activeProcess?.kill(ProcessSignal.sigkill);
    } catch (_) {}
    _activeProcess = null;
  }

  Future<void> _startAndPump({
    required String executable,
    required List<String> arguments,
    required String errorPrefix,
    required String workDir,
    required Map<String, String> env,
    required void Function(String, Ln) out,
  }) async {
    Process process;
    try {
      process = await Process.start(
        executable,
        arguments,
        workingDirectory: workDir,
        environment: env,
      );
    } catch (err) {
      out('$errorPrefix: $err', Ln.stderr);
      return;
    }
    await _pump(process, out);
  }

  Future<void> _pump(
    Process process,
    void Function(String, Ln) out, {
    Duration timeout = const Duration(seconds: 45),
  }) async {
    _activeProcess = process;
    final subOut = process.stdout
        .map((chunk) => utf8.decode(chunk, allowMalformed: true))
        .transform(const LineSplitter())
        .listen((l) => out(l, Ln.stdout));
    final subErr = process.stderr
        .map((chunk) => utf8.decode(chunk, allowMalformed: true))
        .transform(const LineSplitter())
        .listen((l) => out(l, Ln.stderr));

    try {
      await process.exitCode.timeout(
        timeout,
        onTimeout: () async {
          try {
            process.kill(ProcessSignal.sigterm);
            // Espera salida ordenada antes de escalar a SIGKILL para no dejar procesos zombis.
            await process.exitCode.timeout(
              const Duration(milliseconds: 500),
              onTimeout: () {
                try {
                  process.kill(ProcessSignal.sigkill);
                } catch (_) {}
                return -1;
              },
            );
          } catch (_) {}
          out(
            'sh: proceso interrumpido por timeout (${timeout.inSeconds}s)',
            Ln.stderr,
          );
          return -1;
        },
      );
    } catch (_) {
      try {
        process.kill(ProcessSignal.sigkill);
      } catch (_) {}
    } finally {
      await subOut.cancel();
      await subErr.cancel();
      if (_activeProcess == process) _activeProcess = null;
    }
  }
}
