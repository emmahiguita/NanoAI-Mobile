part of 'pty_shell.dart';

/// Bucle de polling PTY y detección de cierre del proceso hijo.
///
/// QUÉ HACE: lee chunks en ráfaga (hasta 8 por tick) desde `com.nanoai/pty`
/// y verifica periódicamente si el proceso hijo sigue vivo.
/// CÓMO FUNCIONA: usa un timer cada 50 ms serializado con `_inFlight`; solo
/// consulta `ptyIsAlive` cada 10 ticks (~500 ms) o tras error de lectura.
/// POR QUÉ: reduce a casi la mitad las llamadas JNI en reposo sin sacrificar
/// latencia interactiva de teclado/salida, y libera el slot C al detectar EOF.
extension _PtySessionPoller on PtySession {
  static const Duration _pollInterval = Duration(milliseconds: 50);
  static const int _aliveCheckStride = 10;

  /// Inicia el temporizador de lectura no bloqueante (idempotente).
  void _startPolling() {
    _poll ??= Timer.periodic(_pollInterval, (_) => _pollOnce());
  }

  /// Ejecuta un ciclo serializado de lectura y comprobación de vida del hijo.
  Future<void> _pollOnce() async {
    if (_closed || _inFlight) return;
    _inFlight = true;
    try {
      var readFailed = false;
      for (var i = 0; i < 8; i++) {
        if (_closed) break;
        try {
          final data = await PtySession._runtime.ptyRead(_id);
          if (_closed) break;
          if (data == null || data.isEmpty) break;
          if (!_out.isClosed) _out.add(data);
          _logger?.event(
            'pty.read.bytes',
            layer: 'pty',
            traceId: _traceId,
            byteCount: data.length,
            data: {'sessionId': _id},
          );
        } catch (e, st) {
          readFailed = true;
          _logger?.event(
            'pty.read.error',
            layer: 'pty',
            traceId: _traceId,
            error: e,
            stackTrace: st,
            data: {'sessionId': _id},
          );
          break;
        }
      }
      if (_closed || _lastAlive != 1) return;
      _pollTicks++;
      if (!readFailed && _pollTicks % _aliveCheckStride != 0) return;
      await _checkProcessAlive();
    } finally {
      _inFlight = false;
    }
  }

  /// Consulta al registro nativo si el hijo PTY sigue vivo y libera el slot si murió.
  Future<void> _checkProcessAlive() async {
    try {
      final alive = await PtySession._runtime.ptyIsAlive(_id);
      if (_closed) return;
      _lastAlive = alive;
      if (alive != 0) return;
      _logger?.event(
        'pty.done',
        layer: 'pty',
        traceId: _traceId,
        data: {'sessionId': _id},
      );
      _closed = true;
      _poll?.cancel();
      _poll = null;
      // Libera el slot nativo del registro C (máx 16) y el master fd al salir.
      try {
        await PtySession._runtime.ptyClose(_id);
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
    } catch (e, st) {
      _logger?.event(
        'pty.alive.error',
        layer: 'pty',
        traceId: _traceId,
        error: e,
        stackTrace: st,
        data: {'sessionId': _id},
      );
    }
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
    PtySession._runtime.ptyClose(_id).ignore();
  }

  /// Cierra la sesión PTY, libera el descriptor master y completa los streams.
  Future<void> _closeAsync() async {
    if (_closed) return;
    _closed = true;
    _poll?.cancel();
    _poll = null;
    try {
      await PtySession._runtime.ptyClose(_id);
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
