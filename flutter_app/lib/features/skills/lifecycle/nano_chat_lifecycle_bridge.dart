// nano_chat_lifecycle_bridge.dart — Puente de latencia cero entre el Chat real y NanoLifecycleEngine.
// QUÉ HACE: Observa turnos resueltos por [ChatTurnRouter] y destila automáticamente patrones
//           exitosos en SQLite sin añadir milisegundos al tiempo de respuesta del usuario.
// CÓMO FUNCIONA: Consulta [NanoLifecycleEngine.matchFast] en RAM (O(1), 0 I/O) y dispara
//                `recordTurnOutcome` de forma asíncrona (`unawaited`) al concluir el turno.
// POR QUÉ EXISTE: Conecta la evolución local al Chat sin duplicar routers ni inflar [ChatSendUseCase].
library;

import 'dart:async';

import '../../../core/models/chat_models.dart';
import '../../chat/domain/chat_turn_route_result.dart';
import 'nano_lifecycle_engine.dart';

/// Puente SRP entre los turnos deterministas del Chat y el motor evolutivo de Nano.
class NanoChatLifecycleBridge {
  const NanoChatLifecycleBridge._();

  /// Registra y destila un turno ya resuelto por [ChatTurnRouter] sin bloquear la UI.
  static void observeRoutedTurn({
    required NanoLifecycleEngine? engine,
    required String userText,
    required ChatTurnRouteResult result,
    required int elapsedMs,
  }) {
    if (engine == null || !result.isHandled || result.isPaused) return;
    final msg = result.message;
    if (msg == null) return;
    final cleanGoal = userText.trim();
    if (cleanGoal.length < 4) return;

    final ok = msg.status != MessageStatus.error;
    final channel = _classifyChannel(cleanGoal, msg);
    final summary = _compactSummary(msg.text);
    // Consulta O(1) en RAM para trazabilidad de hit sin bloquear el hilo UI.
    engine.matchFast(cleanGoal);
    unawaited(
      engine.recordTurnOutcome(
        goal: cleanGoal,
        channel: channel,
        ok: ok,
        latencyMs: elapsedMs,
        summary: summary,
      ),
    );
  }

  static String _classifyChannel(String goal, ChatMessage msg) {
    final lower = goal.toLowerCase();
    if (lower.contains('clima') || lower.contains('lluvia') || lower.contains('radar')) {
      return 'weather';
    }
    if (lower.contains('whatsapp') || lower.contains('telegram') || lower.contains('envia') || lower.contains('envía')) {
      return 'messaging';
    }
    if (lower.contains('linux') || lower.startsWith('ls ') || lower.startsWith('cd ')) {
      return 'linux';
    }
    if (msg.source == MessageSource.device) return 'device';
    return 'chat_fast';
  }

  static String _compactSummary(String text) {
    final singleLine = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (singleLine.length <= 96) return singleLine;
    return '${singleLine.substring(0, 93)}...';
  }
}
