import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'terminal_types.dart';

/// Ejecutor de binarios reales del sistema anfitrión (Linux/macOS) y `sh -c`.
///
/// Qué hace: detecta `/bin/sh` y binarios/applets de `busybox` en el PATH del
/// host, lanza procesos con `workingDirectory` en el sandbox y transmite
/// stdout/stderr en tiempo real.
/// Cómo funciona: cachea la disponibilidad de binarios, decodifica salidas con
/// `Utf8Decoder(allowMalformed: true)` para evitar caídas en bytes binarios, y
/// aplica timeout con escalación controlada `SIGTERM -> SIGKILL` sin timers
/// huérfanos.
/// Por qué existe: separa la gestión de procesos del sistema operativo del
/// fallback `dart:io` y previene procesos zombis.
class RealFsHostRunner {
  /// Shell real del host (`sh`) detectado una vez. Null en Windows/Android.
  static final String? hostSh = _findHostSh();

  static final Map<String, bool> _binCache = {};
  static bool? _haveBusybox;

  Process? _activeProcess;
  Timer? _killEscalationTimer;

  bool get hasRealShell => hostSh != null;

  static String? _findHostSh() {
    if (Platform.isWindows) return null;
    try {
      final r = Process.runSync('sh', const ['-c', 'command -v sh']);
      if (r.exitCode == 0 && (r.stdout as String).trim().isNotEmpty) {
        return (r.stdout as String).trim();
      }
    } catch (_) {}
    return null;
  }

  /// Resuelve el binario nativo del host o `busybox` si existe.
  Future<String?> resolveBinary(String name) async {
    final sh = hostSh;
    if (sh == null) return null;
    final cached = _binCache[name];
    if (cached == true) return name;
    if (cached == false) return _resolveBusybox();
    try {
      final r = await Process.run(sh, ['-c', r'command -v "$1"', 'sh', name]);
      final ok = r.exitCode == 0 && (r.stdout as String).trim().isNotEmpty;
      _binCache[name] = ok;
      if (ok) return name;
    } catch (_) {
      _binCache[name] = false;
    }
    return _resolveBusybox();
  }

  Future<String?> _resolveBusybox() async {
    final sh = hostSh;
    if (sh == null) return null;
    if (_haveBusybox != null) return _haveBusybox! ? 'busybox' : null;
    try {
      final r = await Process.run(sh, ['-c', 'command -v busybox']);
      final ok = r.exitCode == 0 && (r.stdout as String).trim().isNotEmpty;
      _haveBusybox = ok;
      return ok ? 'busybox' : null;
    } catch (_) {
      _haveBusybox = false;
      return null;
    }
  }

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

  /// Ejecuta una línea completa de shell vía `sh -c` dentro de [workDir].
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
    await _startAndPump(
      executable: sh,
      arguments: ['-c', cmd],
      errorPrefix: 'sh',
      workDir: workDir,
      env: env,
      out: out,
    );
  }

  /// Termina de inmediato cualquier proceso activo y cancela timers pendientes.
  void killActiveProcess() {
    _killEscalationTimer?.cancel();
    _killEscalationTimer = null;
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
    const decoder = Utf8Decoder(allowMalformed: true);
    final subOut = process.stdout
        .transform(decoder)
        .transform(const LineSplitter())
        .listen((l) => out(l, Ln.stdout));
    final subErr = process.stderr
        .transform(decoder)
        .transform(const LineSplitter())
        .listen((l) => out(l, Ln.stderr));

    try {
      await process.exitCode.timeout(
        timeout,
        onTimeout: () {
          try {
            process.kill(ProcessSignal.sigterm);
            _killEscalationTimer?.cancel();
            _killEscalationTimer = Timer(const Duration(milliseconds: 500), () {
              try {
                process.kill(ProcessSignal.sigkill);
              } catch (_) {}
            });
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
      _killEscalationTimer?.cancel();
      _killEscalationTimer = null;
      await subOut.cancel();
      await subErr.cancel();
      if (_activeProcess == process) _activeProcess = null;
    }
  }
}
