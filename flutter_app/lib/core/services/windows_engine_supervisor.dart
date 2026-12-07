// windows_engine_supervisor.dart
//
// QUÉ HACE:
// Supervisa el motor local de inferencia GGUF (`nanortime.exe` o `llama-server.exe`)
// en Windows, Linux y macOS cuando se ejecuta NanoAI Flutter en escritorio.
//
// CÓMO FUNCIONA:
// - Si ya existe un servidor vivo en `127.0.0.1:$port` con el mismo modelo (o sin cambio de ruta),
//   se enlaza a él sin duplicar procesos. Si el modelo cambió, reinicia el proceso con el nuevo GGUF.
// - Localiza `nanortime.exe`, busca puerto libre si el predeterminado está ocupado y lo ejecuta con
//   `--server --port <port> --model <path>` (o `--no-model` si aún no hay archivo seleccionado).
// - En `stop()` termina el subproceso hijo de forma determinista para liberar RAM/VRAM.
//
// POR QUÉ EXISTE:
// Permite descargar y ejecutar modelos GGUF locales desde Modelos/Chat en Windows (< 199 líneas).
library;

import 'dart:async';
import 'dart:io';

import 'windows_engine_health_probe.dart';
import 'windows_engine_port_allocator.dart';
import 'windows_engine_model_resolver.dart';

class WindowsEngineSupervisor {
  WindowsEngineSupervisor._();
  static final WindowsEngineSupervisor instance = WindowsEngineSupervisor._();

  Process? _process;
  String _state = 'idle';
  int _port = 8080;
  String? _modelPath;
  String? _resolvedGgufPath;
  String? _reason;
  void Function(Map<dynamic, dynamic> state)? _listener;
  /// Serializa `start()`: dos llamadas concurrentes (boot + selección de
  /// modelo) no deben lanzar dos procesos ni competir por el puerto.
  Future<bool>? _startInFlight;
  int _requestedPort = 8080;
  String? _requestedModel;

  void setListener(void Function(Map<dynamic, dynamic> state)? listener) {
    _listener = listener;
  }

  Map<String, Object?> getState() => <String, Object?>{
        'state': _state,
        'port': _port,
        'pid': _process?.pid,
        'process_alive': _process != null,
        'modelPath': _modelPath,
        'reason': _reason,
      };

  void _emit(String nextState, {String? reason}) {
    _state = nextState;
    _reason = reason;
    _listener?.call(getState());
  }

  /// Liveness: `/health` responde 200 con `{"status":"ok"}`.
  Future<Map<String, Object?>?> checkHealth({int? port}) =>
      const WindowsEngineHealthProbe().liveness(port ?? _port);

  /// Readiness real: `/readiness` 200 con `state=MODEL_READY`.
  Future<Map<String, Object?>?> checkReady({int? port}) =>
      const WindowsEngineHealthProbe().readiness(port ?? _port);

  /// Indica si existe un binario local (`nanortime.exe` / `llama-server.exe`) usable en este equipo.
  bool get hasEngineBinary => WindowsEngineModelResolver.findEngineBinary() != null;

  /// Inicia o reinicia el motor GGUF local en escritorio cuando cambia el
  /// modelo o puerto. Las llamadas concurrentes comparten la misma operación.
  Future<bool> start({int port = 8080, String? modelPath}) {
    final inFlight = _startInFlight;
    if (inFlight != null) {
      if (_requestedPort == port && _requestedModel == modelPath) {
        return inFlight;
      }
      // Distinto destino: esperar el arranque actual y luego aplicar el nuevo.
      return inFlight.then((_) => start(port: port, modelPath: modelPath));
    }
    _requestedPort = port;
    _requestedModel = modelPath;
    final operation = _startInternal(port: port, modelPath: modelPath);
    _startInFlight = operation.whenComplete(() {
      _startInFlight = null;
    });
    return _startInFlight!;
  }

  Future<bool> _startInternal({required int port, String? modelPath}) async {
    final normalizedModel =
        (modelPath != null && modelPath.isNotEmpty) ? modelPath : null;
    final resolved = WindowsEngineModelResolver.resolve(normalizedModel);
    if (resolved.error != null) {
      _emit('failed', reason: resolved.error);
      return false;
    }
    final nextGguf = resolved.ggufPath ?? _resolvedGgufPath;
    final sameTarget = _process != null &&
        _port == port &&
        (nextGguf == null || nextGguf == _resolvedGgufPath);
    if (sameTarget && _state == 'starting') {
      // El proceso ya está cargando el mismo destino: no matarlo para
      // reiniciar. `_pollUntilReady` sigue reportando el estado.
      return true;
    }

    late final int selectedPort;
    try {
      selectedPort = _process != null && _port == port
          ? port
          : await WindowsEnginePortAllocator.select(preferred: port);
    } on SocketException catch (error) {
      _emit('failed', reason: 'No se encontró un puerto local libre: $error');
      return false;
    }
    _port = selectedPort;
    if (normalizedModel != null) _modelPath = normalizedModel;
    if (resolved.ggufPath != null) _resolvedGgufPath = resolved.ggufPath;

    // 1. Reutiliza el servidor activo solo si corre el mismo GGUF solicitado
    //    y ya reporta MODEL_READY (no solo socket vivo).
    if (sameTarget || (_process == null && normalizedModel == null)) {
      final alreadyReady = await checkReady(port: selectedPort);
      if (alreadyReady != null) {
        _emit('ready');
        return true;
      }
    }

    // 2. Localizar binario nativo antes de reiniciar.
    final binary = WindowsEngineModelResolver.findEngineBinary();
    if (binary == null) {
      _emit('failed', reason: 'Motor GGUF local no encontrado junto a nanoai.exe.');
      return false;
    }

    await stop();
    if (normalizedModel != null) _modelPath = normalizedModel;
    if (resolved.ggufPath != null) _resolvedGgufPath = resolved.ggufPath;
    _emit('starting');
    try {
      final hasModel = _resolvedGgufPath != null && _resolvedGgufPath!.isNotEmpty;
      final args = binary.toLowerCase().endsWith('llama-server.exe')
          ? <String>[
              '--host', '127.0.0.1', '--port', '$selectedPort',
              if (hasModel) ...['-m', _resolvedGgufPath!],
            ]
          : <String>[
              '--server', '--bind', '127.0.0.1', '--port', '$selectedPort',
              if (hasModel) ...['--model', _resolvedGgufPath!] else '--no-model',
            ];
      final proc = await Process.start(binary, args, workingDirectory: File(binary).parent.path);
      // Drena stdout/stderr en segundo plano para evitar bloqueo del pipe del subproceso.
      proc.stdout.drain<void>().ignore();
      proc.stderr.drain<void>().ignore();
      _process = proc;
      unawaited(
        proc.exitCode.then((code) {
          if (_process?.pid == proc.pid) {
            _process = null;
            _emit('failed', reason: 'Proceso motor terminó (exit $code)');
          }
        }),
      );
      unawaited(_pollUntilReady(selectedPort));
      return true;
    } catch (e) {
      _emit('failed', reason: 'No se pudo iniciar motor local: $e');
      return false;
    }
  }

  Future<void> _pollUntilReady(int port) async {
    // 180s: un GGUF de 2-3 GB en un portátil puede tardar 30-90s en cargar;
    // 30s cortaba cargas legítimas. El estado debe seguir 'starting'.
    for (var i = 0; i < 360; i++) {
      if (_state != 'starting') return;
      final ready = await checkReady(port: port);
      if (ready != null) {
        _emit('ready');
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    if (_state == 'starting') {
      await _terminateProcess(_process);
      _process = null;
      _emit('failed', reason: 'Timeout esperando /readiness del motor local.');
    }
  }

  Future<void> _terminateProcess(Process? proc) async {
    if (proc == null) return;
    try {
      proc.kill(ProcessSignal.sigterm);
      await proc.exitCode.timeout(const Duration(milliseconds: 800));
    } catch (_) {
      try {
        proc.kill(ProcessSignal.sigkill);
      } catch (_) {}
    }
  }

  /// Detiene el proceso hijo supervisado liberando memoria nativa.
  Future<bool> stop() async {
    final proc = _process;
    _process = null;
    await _terminateProcess(proc);
    _emit('idle');
    return true;
  }
}
