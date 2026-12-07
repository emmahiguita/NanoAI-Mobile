import 'dart:async';

/// Controlador de reconexión con *exponential backoff* y `sessionResumption` para Gemini Live.
///
/// QUÉ HACE:
/// Almacena el `resumptionHandle` oficial de la sesión WebSocket y coordina los reintentos
/// escalonados cuando llega un aviso `GoAway` o ocurre un corte de red (Wi-Fi ↔ 4G).
///
/// CÓMO FUNCIONA:
/// Programa un `Timer` único por intento usando la secuencia `1s → 2s → 4s → 8s → 12s`
/// (o `250ms` si el servidor pidió reconexión proactiva con `GoAway`), y libera el timer
/// de forma determinista en `cancel()`.
///
/// POR QUÉ EXISTE:
/// Desacopla la resiliencia de red del ciclo de audio en [LiveVoiceSession] (SRP, < 80 líneas).
class LiveVoiceReconnector {
  static const List<int> _backoffMs = [1000, 2000, 4000, 8000, 12000];

  Timer? _timer;
  String? _handle;
  int _attempts = 0;
  int _resumeFailures = 0;

  String? get handle => _handle;
  bool get isScheduled => _timer != null;
  bool get exhausted => _attempts >= _backoffMs.length;

  /// Actualiza el handle de reanudación emitido por el servidor.
  void updateHandle(String? newHandle, {required bool resumable}) {
    if (resumable && newHandle != null && newHandle.isNotEmpty) {
      _handle = newHandle;
    }
  }

  /// Restablece contadores tras confirmar `setupComplete`.
  void markConnected() {
    _attempts = 0;
    _resumeFailures = 0;
  }

  /// V16: cuenta intentos fallidos de reanudación; tras 2 fuerza una sesión fresca
  /// (un handle expirado/rechazado nunca vuelve a ser válido).
  void markAttemptFailed() {
    _resumeFailures++;
    if (_resumeFailures >= 2) {
      _handle = null;
      _resumeFailures = 0;
    }
  }

  /// Programa el siguiente intento; devuelve `false` si se agotaron los reintentos.
  bool schedule({
    required bool immediate,
    required Future<void> Function(String? handle) onAttempt,
  }) {
    if (_timer != null) return true;
    if (exhausted) return false;
    final delayMs = immediate ? 250 : _backoffMs[_attempts];
    _attempts++;
    _timer = Timer(Duration(milliseconds: delayMs), () {
      _timer = null;
      unawaited(onAttempt(_handle));
    });
    return true;
  }

  /// Cancela cualquier reconexión pendiente y reinicia el contador.
  void cancel() {
    _timer?.cancel();
    _timer = null;
    _attempts = 0;
  }
}
