// bot_cancellation_token.dart — Token cooperativo de cancelación en vivo para turnos ReAct.
//
// QUÉ HACE:
// Permite que la UI (ej. `BotTestDialog`) aborte de inmediato un turno ReAct largo sin esperar
// a que venzan los timeouts de LLM o herramientas.
//
// CÓMO FUNCIONA:
// Usa un [Completer] de una sola emisión (`onCancel`) que compite con las llamadas asíncronas
// mediante [Future.any], garantizando idempotencia y cero fugas de memoria.
//
// POR QUÉ EXISTE:
// Da control humano instantáneo sobre agentes autónomos (< 45 líneas, SRP).
library;

import 'dart:async';

/// Excepción controlada lanzada al cancelar manualmente una ejecución de bot.
final class BotCancelledException implements Exception {
  const BotCancelledException();
  @override
  String toString() => 'Ejecución cancelada por el usuario.';
}

/// Señal cooperativa de cancelación para un turno de [BotAgentDispatcher].
final class BotCancellationToken {
  final Completer<void> _completer = Completer<void>();

  bool get isCancelled => _completer.isCompleted;
  Future<void> get onCancel => _completer.future;

  /// Solicita la cancelación inmediata (idempotente).
  void cancel() {
    if (!_completer.isCompleted) _completer.complete();
  }

  /// Compite [future] contra [onCancel], lanzando [BotCancelledException] si se cancela antes.
  Future<T> race<T>(Future<T> future) {
    if (isCancelled) return Future<T>.error(const BotCancelledException());
    return Future.any<T>([
      future,
      onCancel.then<T>((_) => throw const BotCancelledException()),
    ]);
  }
}
