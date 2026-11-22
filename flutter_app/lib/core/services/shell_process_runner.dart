import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'nano_runtime_api.dart';

/// Ejecuta procesos no-interactivos vía `Process.start`, transmite stdout/stderr
/// en tiempo real y gestiona el ciclo de vida de procesos activos/etiquetados.
///
/// Encapsula `_running`, `_tracked` y la terminación recursiva del árbol de
/// procesos para aislar la gestión de `dart:io` [Process] del resto de [ShellExecutor].
class ShellProcessRunner {
  final List<Process> _running = [];
  final Map<String, Process> _tracked = {};
  final Future<Object?> Function(List<String> args) _pkillRunner;

  /// Crea el runner. [_pkillRunner] delega `pkill` al ejecutor BusyBox sin
  /// introducir dependencia circular con [ShellExecutor].
  ShellProcessRunner({
    required Future<Object?> Function(List<String> args) pkillRunner,
  }) : _pkillRunner = pkillRunner;

  /// Lanza [command] con [args] haciendo streaming línea por línea.
  ///
  /// Si supera [timeout], termina el árbol completo y retorna `-1`.
  /// Si `Process.start` falla (p.ej. SELinux), intenta fallback vía `probeExec`
  /// y retorna `-126` ante error interno irreproducible.
  Future<int> stream({
    required String command,
    required List<String> args,
    required String workDir,
    required Map<String, String> environment,
    void Function(String line)? onOut,
    void Function(String line)? onErr,
    Duration timeout = const Duration(seconds: 30),
    String? trackTag,
  }) async {
    Process? proc;
    try {
      proc = await Process.start(
        command,
        args,
        workingDirectory: workDir,
        environment: environment.isNotEmpty ? environment : null,
      );
      final p = proc;
      _running.add(p);
      if (trackTag != null) _tracked[trackTag] = p;

      final outSub = p.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) => onOut?.call(line));

      final errSub = p.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) => onErr?.call(line));

      final exitCode = await p.exitCode.timeout(
        timeout,
        onTimeout: () {
          // TER-23: Matar padre e hijos para no dejar subprocesos huérfanos.
          terminateProcessTree(p);
          return -1;
        },
      );

      // Timeout defensivo si procesos hijos mantienen descriptores abiertos.
      await outSub
          .asFuture<void>()
          .timeout(const Duration(milliseconds: 600), onTimeout: () => null);
      await errSub
          .asFuture<void>()
          .timeout(const Duration(milliseconds: 600), onTimeout: () => null);

      _running.remove(p);
      if (trackTag != null) _tracked.remove(trackTag);
      return exitCode;
    } catch (e) {
      _running.remove(proc);
      if (trackTag != null) _tracked.remove(trackTag);
      return _fallbackProbeExec(command, args, onOut, onErr, e);
    }
  }

  /// Fallback nativo sin streaming cuando `Process.start` es bloqueado.
  Future<int> _fallbackProbeExec(
    String command,
    List<String> args,
    void Function(String line)? onOut,
    void Function(String line)? onErr,
    Object originalError,
  ) async {
    try {
      final map = await NanoRuntimeApi.instance.probeExec(command, args);
      if (map != null) {
        final out = (map['out'] as String? ?? '');
        final err = (map['err'] as String? ?? '');
        for (final line in out.split('\n')) {
          if (line.isNotEmpty) onOut?.call(line);
        }
        for (final line in err.split('\n')) {
          if (line.isNotEmpty) onErr?.call(line);
        }
        return (map['rc'] as int?) ?? 1;
      }
    } catch (_) {}
    onErr?.call('exec bloqueado: $originalError');
    return -126; // -126 = error interno, distinto de 127 (command not found)
  }

  /// Mata el proceso [p] y su árbol de hijos: SIGTERM inmediato y SIGKILL a 1.5s.
  void terminateProcessTree(Process p) {
    try {
      p.kill(ProcessSignal.sigterm);
    } catch (_) {}
    try {
      _pkillRunner(['pkill', '-TERM', '-P', '${p.pid}']);
    } catch (_) {}
    Future.delayed(const Duration(milliseconds: 1500), () {
      try {
        p.kill(ProcessSignal.sigkill);
      } catch (_) {}
      try {
        _pkillRunner(['pkill', '-KILL', '-P', '${p.pid}']);
      } catch (_) {}
    });
  }

  /// Mata un proceso rastreado por [tag] junto con su árbol de hijos.
  bool killTracked(String tag) {
    final p = _tracked.remove(tag);
    if (p == null) return false;
    terminateProcessTree(p);
    return true;
  }

  /// Envía SIGTERM directo al proceso rastreado por [tag].
  bool killTag(String tag) {
    final p = _tracked.remove(tag);
    if (p == null) return false;
    try {
      p.kill(ProcessSignal.sigterm);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Mata todos los procesos activos registrados. Llamar en `dispose()`.
  void killAll() {
    for (final p in List.of(_running)) {
      try {
        p.kill(ProcessSignal.sigterm);
      } catch (_) {}
    }
    _running.clear();
    // Segunda pasada por si callbacks asíncronos agregaron procesos en paralelo.
    if (_running.isNotEmpty) {
      for (final p in List.of(_running)) {
        try {
          p.kill(ProcessSignal.sigterm);
        } catch (_) {}
      }
      _running.clear();
    }
  }
}
