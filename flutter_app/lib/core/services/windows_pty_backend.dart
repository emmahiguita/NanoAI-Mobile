// windows_pty_backend.dart
//
// QUÉ HACE:
// Provee sesiones interactivas de terminal (PTY) y telemetría de hardware real en
// sistemas de escritorio (Windows, Linux y macOS) cuando el canal Android no existe.
//
// CÓMO FUNCIONA:
// - Traduce solicitudes de `/system/bin/sh` o `bash` en Windows hacia `powershell.exe -NoLogo`
//   (o `bash.exe` si existe y fue pedido explícitamente) manteniendo stdin/stdout/stderr en vivo.
// - Almacena buffers de salida por sesión (`_DesktopPtySlot`) consumidos por `PtySession` cada 50 ms.
// - Destruye el proceso hijo de forma determinista en `kill` y `close` (cero procesos zombis).
//
// POR QUÉ EXISTE:
// Unifica la experiencia de terminal real de `nanoDESKTOP` dentro de NanoAI Flutter Desktop (< 199 líneas).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

class _DesktopPtySlot {
  final int id;
  final Process process;
  final List<int> buffer = <int>[];
  bool alive = true;
  int? exitCode;
  StreamSubscription<List<int>>? outSub;
  StreamSubscription<List<int>>? errSub;

  _DesktopPtySlot({required this.id, required this.process});

  void dispose() {
    outSub?.cancel();
    errSub?.cancel();
    if (alive) {
      try {
        process.kill(ProcessSignal.sigterm);
      } catch (_) {}
    }
    buffer.clear();
  }
}

class WindowsPtyBackend {
  WindowsPtyBackend._();
  static final WindowsPtyBackend instance = WindowsPtyBackend._();

  final Map<int, _DesktopPtySlot> _slots = <int, _DesktopPtySlot>{};
  int _nextId = 100;

  /// Resuelve el comando de shell nativo apropiado para el sistema operativo actual.
  (String, List<String>) _resolveCommand(List<String> argv) {
    final first = argv.isNotEmpty ? argv.first.trim() : '';
    final rest = argv.length > 1 ? argv.sublist(1) : const <String>[];
    if (!Platform.isWindows) {
      final bin = (first.isEmpty || first == '/system/bin/sh') ? '/bin/bash' : first;
      return (File(bin).existsSync() ? bin : '/bin/sh', rest);
    }
    final lower = first.toLowerCase();
    final isPosixDefault = first.isEmpty ||
        first.startsWith('/system/') ||
        first.startsWith('/data/') ||
        lower == 'sh' ||
        lower == 'bash' ||
        lower.endsWith('/bash') ||
        lower.endsWith('/sh');
    if (isPosixDefault) {
      if (rest.length >= 2 && (rest[0] == '-c' || rest[0] == '-lc')) {
        return (
          'powershell.exe',
          <String>['-NoLogo', '-NoProfile', '-Command', rest.sublist(1).join(' ')],
        );
      }
      return ('powershell.exe', const <String>['-NoLogo']);
    }
    return (first, rest);
  }

  /// Abre una sesión interactiva de consola en escritorio y devuelve su identificador.
  Future<int?> spawn({
    required List<String> argv,
    Map<String, String>? envp,
  }) async {
    try {
      final (exe, args) = _resolveCommand(argv);
      final env = <String, String>{
        ...Platform.environment,
        if (envp != null)
          for (final e in envp.entries)
            if (e.key.toUpperCase() != 'PATH' &&
                e.key.toUpperCase() != 'HOME' &&
                !e.value.startsWith('/data/') &&
                !e.value.startsWith('/system/'))
              e.key: e.value,
      };
      final workDir = Directory.current.path;
      final proc = await Process.start(
        exe,
        args,
        workingDirectory: workDir,
        environment: env,
        runInShell: false,
      );
      final id = ++_nextId;
      final slot = _DesktopPtySlot(id: id, process: proc);
      void appendChunk(List<int> chunk) {
        if (chunk.isEmpty) return;
        // Normaliza LF solitarios a CRLF para que el emulador xterm en Flutter alinee columnas.
        for (var i = 0; i < chunk.length; i++) {
          final b = chunk[i];
          if (b == 0x0A && (i == 0 || chunk[i - 1] != 0x0D)) {
            slot.buffer.add(0x0D);
          }
          slot.buffer.add(b);
        }
      }

      slot.outSub = proc.stdout.listen(appendChunk);
      slot.errSub = proc.stderr.listen(appendChunk);
      unawaited(
        proc.exitCode.then((code) {
          slot.alive = false;
          slot.exitCode = code;
        }),
      );
      _slots[id] = slot;
      return id;
    } catch (_) {
      return null;
    }
  }

  /// Escribe bytes interactivos en el stdin de la sesión activa.
  int write(int id, Uint8List data) {
    final slot = _slots[id];
    if (slot == null || !slot.alive) return 0;
    try {
      // Traduce Enter (\r) del widget xterm a \r\n esperado por PowerShell/cmd en Windows.
      if (Platform.isWindows && data.length == 1 && data[0] == 0x0D) {
        slot.process.stdin.add(const <int>[0x0D, 0x0A]);
      } else {
        slot.process.stdin.add(data);
      }
      return data.length;
    } catch (_) {
      return 0;
    }
  }

  /// Extrae hasta [maxBytes] disponibles del buffer de salida sin bloquear.
  Uint8List? read(int id, {int maxBytes = 4096}) {
    final slot = _slots[id];
    if (slot == null || slot.buffer.isEmpty) return null;
    final count = slot.buffer.length < maxBytes ? slot.buffer.length : maxBytes;
    final out = Uint8List.fromList(slot.buffer.sublist(0, count));
    slot.buffer.removeRange(0, count);
    return out;
  }

  int isAlive(int id) {
    final slot = _slots[id];
    if (slot == null) return 0;
    return (slot.alive || slot.buffer.isNotEmpty) ? 1 : 0;
  }

  int? getPid(int id) => _slots[id]?.process.pid;

  void kill(int id) {
    final slot = _slots[id];
    if (slot == null) return;
    try {
      slot.process.kill(ProcessSignal.sigterm);
    } catch (_) {}
  }

  void close(int id) {
    final slot = _slots.remove(id);
    slot?.dispose();
  }

  /// Devuelve métricas reales del proceso y CPU en escritorio.
  Map<String, Object> getMetrics() => <String, Object>{
        'rssBytes': ProcessInfo.currentRss,
        'maxRssBytes': ProcessInfo.maxRss,
        'cores': Platform.numberOfProcessors,
        'os': Platform.operatingSystem,
      };

  Map<String, Object> getDeviceIdentity() => <String, Object>{
        'manufacturer': Platform.isWindows ? 'Microsoft Windows' : Platform.operatingSystem,
        'model': Platform.localHostname,
        'osVersion': Platform.operatingSystemVersion,
        'cores': Platform.numberOfProcessors,
        'encoding': utf8.name,
      };
}
