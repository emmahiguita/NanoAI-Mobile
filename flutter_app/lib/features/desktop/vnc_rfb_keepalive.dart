import 'dart:async';
import 'package:flutter/foundation.dart';

/// Coordina temporizadores de sesión VNC: heartbeat, coalescencia 60 Hz y resize.
///
/// Qué hace: mantiene el keepalive de 30s/60s, agrupa actualizaciones de
/// píxeles en ráfagas de 16 ms (~60 Hz) y controla el timeout (4s) de
/// `SetDesktopSize`.
/// Cómo funciona: encapsula los `Timer` y el `Completer<bool>` de resize,
/// cancelando todo limpiamente en `reset()` para evitar callbacks tardíos.
/// Por qué existe: evita mezclar gestión de timers y estado asíncrono con la
/// lógica de socket en `VncClient`.
class VncRfbKeepalive {
  static const _heartbeatInterval = Duration(seconds: 30);
  static const _frameTimeout = Duration(seconds: 60);
  static const _presentInterval = Duration(milliseconds: 16);
  static const _resizeTimeout = Duration(seconds: 4);

  Timer? _heartbeatTimer;
  Timer? _presentTimer;
  Timer? _resizeTimer;
  Completer<bool>? _resizeResult;
  bool _presentScheduled = false;
  DateTime _lastFrameTime = DateTime.now();
  DateTime? _probeSentAt;

  bool get isResizeInFlight => _resizeResult != null;

  /// Registra que llegó un `FramebufferUpdate` completo y reinicia el probe.
  void markFrameReceived() {
    _lastFrameTime = DateTime.now();
    _probeSentAt = null;
  }

  /// Inicia el latido periódico de detección de sockets muertos.
  void startHeartbeat({
    required bool Function() isActive,
    required void Function(bool incremental, {bool force}) onRequestUpdate,
    required VoidCallback onTimeout,
  }) {
    _heartbeatTimer?.cancel();
    _lastFrameTime = DateTime.now();
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) {
      if (!isActive()) return;
      final now = DateTime.now();
      if (_probeSentAt != null &&
          now.difference(_probeSentAt!) >= _frameTimeout) {
        onTimeout();
      } else if (_probeSentAt == null &&
          now.difference(_lastFrameTime) >= _heartbeatInterval) {
        _probeSentAt = now;
        onRequestUpdate(false, force: true);
      } else {
        onRequestUpdate(true);
      }
    });
  }

  /// Programa la emisión de un frame a lo sumo cada 16 ms (coalescencia).
  void schedulePresent({
    required bool Function() canPresent,
    required VoidCallback onEmit,
  }) {
    if (!canPresent() || _presentScheduled) return;
    _presentScheduled = true;
    _presentTimer ??= Timer(_presentInterval, () {
      _presentTimer = null;
      _presentScheduled = false;
      onEmit();
    });
  }

  /// Inicia la espera de respuesta a `SetDesktopSize` con timeout de 4s.
  Future<bool> beginResize({required VoidCallback onTimeout}) {
    final result = Completer<bool>();
    _resizeResult = result;
    _resizeTimer = Timer(_resizeTimeout, () {
      onTimeout();
      finishResize(false);
    });
    return result.future;
  }

  /// Completa la petición de resize pendiente si aún no terminó.
  void finishResize(bool success) {
    _resizeTimer?.cancel();
    _resizeTimer = null;
    final result = _resizeResult;
    _resizeResult = null;
    if (result != null && !result.isCompleted) result.complete(success);
  }

  /// Cancela todos los timers activos al desconectar.
  void reset() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _presentTimer?.cancel();
    _presentTimer = null;
    _presentScheduled = false;
    _probeSentAt = null;
    finishResize(false);
  }
}
