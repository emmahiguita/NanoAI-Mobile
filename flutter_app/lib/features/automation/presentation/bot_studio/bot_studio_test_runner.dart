import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_event.dart';
import '../../engine/bot/bot_agent_dispatcher.dart';
import '../../engine/bot/bot_cancellation_token.dart';
import '../../engine/bot/bot_execution_result.dart';
import '../../engine/bot/bot_tool_call_extractor.dart';

/// Adapta los comandos de prueba de Studio al dispatcher y a la gobernanza de seguridad.
abstract final class BotStudioTestRunner {
  /// Ejecuta un turno como acción iniciada por el dueño y conserva el contexto reciente.
  static Future<BotExecutionResult> run({
    required BotDefinition bot,
    required String text,
    required BotExecutionResult? lastResult,
    required List<Map<String, String>> history,
    required BotAgentDispatcher dispatcher,
    bool confirmed = false,
    BotCancellationToken? cancelToken,
  }) {
    final pending = confirmed
        ? BotToolCallExtractor.pendingPayloadFrom(lastResult)
        : null;
    final event = BotEvent(
      id: 'studio_${DateTime.now().millisecondsSinceEpoch}',
      type: BotEventType.message,
      channel: 'terminal',
      senderId: 'studio_owner',
      senderName: 'Dueño (Bot Studio)',
      payload: {
        'text': text,
        'source': 'bot_studio',
        if (pending != null) 'pending_call': pending,
      },
      timestamp: DateTime.now(),
    );
    return dispatcher.dispatch(
      bot: bot,
      event: event,
      recentHistory: List<Map<String, String>>.unmodifiable(history),
      confirmed: confirmed,
      ownerInitiated: true,
      cancelToken: cancelToken,
    );
  }
}
