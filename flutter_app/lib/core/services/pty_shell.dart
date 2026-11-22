import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'nano_runtime_api.dart';
import 'terminal_audit_logger.dart';

part 'pty_session_poller.part.dart';

/// Sesión interactiva sobre el canal nativo `com.nanoai/pty` (`libnanoshell.so`).
///
/// QUÉ HACE: encapsula apertura, escritura, resize, señales y cierre de un
/// pseudo-terminal POSIX real (`isatty() == true`) en Android.
/// CÓMO FUNCIONA: delega el ciclo de lectura en `_PtySessionPoller` y mantiene
/// los streams broadcast `output` y `done` con limpieza idempotente.
/// POR QUÉ: separa el contrato público del bucle de polling (< 200 líneas) y
/// evita fugas de slots nativos en `pty_session_registry.c`.
class PtySession {
  static NanoRuntimeApi get _runtime => NanoRuntimeApi.instance;

  final int _id;
  final StreamController<Uint8List> _out = StreamController.broadcast();
  final StreamController<void> _done = StreamController.broadcast();
  Timer? _poll;
  bool _closed = false;
  bool _inFlight = false;
  int _lastAlive = 1;
  int _pollTicks = 0;
  final TerminalAuditLogger? _logger;
  final String? _traceId;

  PtySession._(this._id, this._logger, this._traceId);

  /// Abre una sesión PTY ejecutando `argv[0]` con entorno y dimensiones iniciales.
  static Future<PtySession> open({
    required List<String> argv,
    Map<String, String>? env,
    String? ldPreload,
    int rows = 24,
    int cols = 80,
    TerminalAuditLogger? logger,
    String? traceId,
  }) async {
    _validateSize(rows, cols);
    logger?.event(
      'pty.spawn.start',
      layer: 'pty',
      traceId: traceId,
      argv: argv,
      data: {'rows': rows, 'cols': cols, 'ldPreload': ldPreload ?? ''},
    );
    final sw = Stopwatch()..start();
    final id = await _runtime.ptySpawn(
      argv: argv,
      envp: env ?? const {},
      ldPreload: ldPreload,
      rows: rows,
      cols: cols,
    );
    if (id == null || id == 0) {
      throw StateError('ptySpawn falló (argv=${argv.join(" ")})');
    }
    final s = PtySession._(id.toInt(), logger, traceId);
    logger?.event(
      'pty.spawn.done',
      layer: 'pty',
      traceId: traceId,
      argv: argv,
      data: {'id': id, 'elapsedMs': sw.elapsedMilliseconds},
    );
    try {
      s._startPolling();
    } catch (_) {
      logger?.event(
        'pty.poll.start_error',
        layer: 'pty',
        traceId: traceId,
        argv: argv,
      );
      s._closeSync();
      rethrow;
    }
    return s;
  }

  /// Valida rango de filas y columnas alineado con `_valid_pty_size` en C.
  static void _validateSize(int rows, int cols) {
    if (rows < 2 || rows > 200) {
      throw RangeError.range(rows, 2, 200, 'rows');
    }
    if (cols < 10 || cols > 400) {
      throw RangeError.range(cols, 10, 400, 'cols');
    }
  }

  int get id => _id;
  Stream<Uint8List> get output => _out.stream;
  Stream<void> get done => _done.stream;
  bool get isClosed => _closed;

  /// Pausa el polling cuando la pestaña queda oculta o la app pasa a segundo plano.
  void pausePolling() {
    _poll?.cancel();
    _poll = null;
  }

  /// Reanuda el polling de forma idempotente al volver la pestaña a primer plano.
  void resumePolling() {
    if (_closed || _poll != null) return;
    _startPolling();
  }

  /// Envía texto UTF-8 como entrada interactiva al master PTY.
  Future<int> write(String text) => writeBytes(utf8.encode(text));

  /// Envía bytes crudos (teclas, secuencias ANSI) al master PTY.
  Future<int> writeBytes(List<int> bytes) async {
    if (_closed) return 0;
    _logger?.event(
      'pty.write.start',
      layer: 'pty',
      traceId: _traceId,
      byteCount: bytes.length,
      data: {'sessionId': _id},
    );
    final written = await _runtime.ptyWrite(_id, Uint8List.fromList(bytes));
    _logger?.event(
      'pty.write.ok',
      layer: 'pty',
      traceId: _traceId,
      byteCount: written,
      data: {'sessionId': _id},
    );
    return written;
  }

  /// Actualiza filas y columnas del PTY y dispara SIGWINCH al proceso hijo.
  Future<void> resize(int rows, int cols) async {
    if (_closed) return;
    _validateSize(rows, cols);
    await _runtime.ptyResize(_id, rows, cols);
    _logger?.event(
      'pty.resize.ok',
      layer: 'pty',
      traceId: _traceId,
      data: {'sessionId': _id, 'rows': rows, 'cols': cols},
    );
  }

  /// Envía una señal POSIX al grupo de procesos del hijo (por defecto SIGINT=2).
  Future<void> signal([int sig = 2]) async {
    if (_closed) return;
    await _runtime.ptyKill(_id, signal: sig);
    _logger?.event(
      'pty.signal.ok',
      layer: 'pty',
      traceId: _traceId,
      data: {'sessionId': _id, 'signal': sig},
    );
  }

  /// Limpieza síncrona de emergencia si falla el arranque del polling tras ptySpawn.
  void _closeSync() {
    if (_closed) return;
    _closed = true;
    _poll?.cancel();
    _poll = null;
    if (!_out.isClosed) _out.close();
    if (!_done.isClosed) {
      _done.add(null);
      _done.close();
    }
    _runtime.ptyClose(_id).ignore();
  }

  /// Cierra la sesión PTY, libera el descriptor master y completa los streams.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _poll?.cancel();
    _poll = null;
    try {
      await _runtime.ptyClose(_id);
      _logger?.event(
        'pty.close.ok',
        layer: 'pty',
        traceId: _traceId,
        data: {'sessionId': _id},
      );
    } catch (e, st) {
      _logger?.event(
        'pty.close.error',
        layer: 'pty',
        traceId: _traceId,
        error: e,
        stackTrace: st,
        data: {'sessionId': _id},
      );
    }
    if (!_out.isClosed) _out.close();
    if (!_done.isClosed) {
      _done.add(null);
      _done.close();
    }
  }
}
