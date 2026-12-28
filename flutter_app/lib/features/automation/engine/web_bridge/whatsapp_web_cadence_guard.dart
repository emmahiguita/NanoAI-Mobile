/// Guardia anti-ban de cadencia y tope horario para envíos por WhatsApp Web.
///
/// QUÉ HACE: Serializa la reserva de turnos de envío imponiendo jitter humano y tope horario.
/// CÓMO FUNCIONA: Encadena llamadas concurrentes mediante una cola FIFO de Futures (`_queue`)
/// para evitar carreras que superen [maxDispatchesPerHour] o envíen sin separación.
/// POR QUÉ EXISTE: Protege la cuenta vinculada frente a ráfagas simultáneas.
library;

import 'dart:async';
import 'dart:math';

/// Resultado de reservar un turno de envío en WhatsApp Web.
final class WebCadenceSlot {
  const WebCadenceSlot.allowed() : allowed = true, reason = '';
  const WebCadenceSlot.blocked(this.reason) : allowed = false;

  final bool allowed;
  final String reason;
}

/// Impone jitter humano entre envíos consecutivos y un tope horario global.
abstract final class WhatsAppWebCadenceGuard {
  static const int maxDispatchesPerHour = 45;
  static const int minHopMs = 2400;
  static const int maxHopMs = 4800;
  static const Duration _window = Duration(hours: 1);

  static final Random _random = Random();
  static final List<DateTime> _timestamps = <DateTime>[];
  static DateTime? _lastDispatchAt;
  static Future<void> _queue = Future<void>.value();

  /// Espera el jitter orgánico de forma serializada y valida el tope por hora.
  static Future<WebCadenceSlot> acquireSlot() {
    final completer = Completer<WebCadenceSlot>();
    _queue = _queue.then((_) async {
      try {
        completer.complete(await _acquireSerialized());
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  static Future<WebCadenceSlot> _acquireSerialized() async {
    final now = DateTime.now();
    _pruneOld(now);
    if (_timestamps.length >= maxDispatchesPerHour) {
      return const WebCadenceSlot.blocked(
        'Tope horario de seguridad en WhatsApp Web alcanzado (45/h); espera unos minutos.',
      );
    }

    final last = _lastDispatchAt;
    if (last != null) {
      final targetGapMs = minHopMs + _random.nextInt(maxHopMs - minHopMs + 1);
      final elapsedMs = now.difference(last).inMilliseconds;
      final remainingMs = targetGapMs - elapsedMs;
      if (remainingMs > 0) {
        await Future<void>.delayed(Duration(milliseconds: remainingMs));
      }
    }

    final afterWait = DateTime.now();
    _pruneOld(afterWait);
    if (_timestamps.length >= maxDispatchesPerHour) {
      return const WebCadenceSlot.blocked(
        'Tope horario de seguridad en WhatsApp Web alcanzado (45/h); espera unos minutos.',
      );
    }
    _lastDispatchAt = afterWait;
    _timestamps.add(afterWait);
    return const WebCadenceSlot.allowed();
  }

  static void _pruneOld(DateTime now) {
    final cutoff = now.subtract(_window);
    _timestamps.removeWhere((t) => t.isBefore(cutoff));
  }
}
