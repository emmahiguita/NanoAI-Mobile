// real_fs_host_resolver.part.dart
//
// QUÉ HACE:
// Detecta el intérprete de shell real del sistema anfitrión (PowerShell/CMD en
// Windows o `/bin/sh` en Linux/macOS) y resuelve binarios ejecutables en PATH.
//
// CÓMO FUNCIONA:
// Usa `where.exe` en Windows y `command -v` en Unix, cacheando los resultados
// en memoria para evitar invocar subprocesos repetidos en cada comando.
//
// POR QUÉ EXISTE:
// Separa el descubrimiento de binarios de la supervisión de procesos (SRP, < 85 líneas).
part of 'real_fs_host_runner.dart';

extension _RealFsHostResolver on RealFsHostRunner {
  static String? _findHostSh() {
    if (Platform.isAndroid || Platform.isIOS) return null;
    if (Platform.isWindows) {
      for (final shell in const ['pwsh.exe', 'powershell.exe', 'cmd.exe']) {
        try {
          final r = Process.runSync('where.exe', [shell]);
          if (r.exitCode == 0) {
            final first = (r.stdout as String)
                .split(RegExp(r'\r?\n'))
                .map((s) => s.trim())
                .firstWhere((s) => s.isNotEmpty, orElse: () => '');
            if (first.isNotEmpty) return first;
          }
        } catch (_) {}
      }
      return null;
    }
    try {
      final r = Process.runSync('sh', const ['-c', 'command -v sh']);
      if (r.exitCode == 0 && (r.stdout as String).trim().isNotEmpty) {
        return (r.stdout as String).trim();
      }
    } catch (_) {}
    return null;
  }

  /// Resuelve el binario nativo del host (o `busybox` en Unix si existe).
  Future<String?> _resolveBinaryImpl(String name) async {
    final sh = RealFsHostRunner.hostSh;
    if (sh == null) return null;
    final cached = RealFsHostRunner._binCache[name];
    if (cached == true) return name;
    if (cached == false) return Platform.isWindows ? null : _resolveBusybox();
    try {
      final r = Platform.isWindows
          ? await Process.run('where.exe', [name])
          : await Process.run(sh, ['-c', r'command -v "$1"', 'sh', name]);
      final ok = r.exitCode == 0 && (r.stdout as String).trim().isNotEmpty;
      RealFsHostRunner._binCache[name] = ok;
      if (ok) return name;
    } catch (_) {
      RealFsHostRunner._binCache[name] = false;
    }
    return Platform.isWindows ? null : _resolveBusybox();
  }

  Future<String?> _resolveBusybox() async {
    final sh = RealFsHostRunner.hostSh;
    if (sh == null) return null;
    if (RealFsHostRunner._haveBusybox != null) {
      return RealFsHostRunner._haveBusybox! ? 'busybox' : null;
    }
    try {
      final r = await Process.run(sh, ['-c', 'command -v busybox']);
      final ok = r.exitCode == 0 && (r.stdout as String).trim().isNotEmpty;
      RealFsHostRunner._haveBusybox = ok;
      return ok ? 'busybox' : null;
    } catch (_) {
      RealFsHostRunner._haveBusybox = false;
      return null;
    }
  }
}
