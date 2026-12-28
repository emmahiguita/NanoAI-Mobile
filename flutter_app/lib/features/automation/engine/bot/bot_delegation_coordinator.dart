// bot_delegation_coordinator.dart — Delegación gobernada entre bots (`bot.delegate`, maxDepth=1).
//
// QUÉ HACE:
// Permite que un bot delegue una subtarea puntual a otro bot especializado habilitado
// (`{"action":"bot.delegate","args":{"bot":"auditor","task":"..."}}`) sin escalar privilegios
// ni caer en bucles infinitos.
//
// CÓMO FUNCIONA:
// Verifica `delegationDepth < maxDepth` y que el destino no esté en `visitedBotIds`, resuelve el
// bot hijo desde [BotRepository], y lo ejecuta estrictamente bajo su propio RBAC y políticas.
//
// POR QUÉ EXISTE:
// Implementa el patrón hierarchical handoff de OpenAI Agents / smolagents en < 100 líneas (SRP).
library;

import '../../application/bot/bot_repository.dart';
import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_event.dart';
import '../execution/agent_tool_dispatcher.dart';
import '../execution/tool_registry.dart' show PolicyVerdict;
import 'bot_agent_dispatcher.dart';
import 'bot_cancellation_token.dart';

/// Coordinador acotado de delegación multi-bot con protección contra ciclos y escalación.
abstract final class BotDelegationCoordinator {
  static const int maxDepth = 1;
  static const String toolName = 'bot.delegate';

  /// Intenta ejecutar una llamada `bot.delegate`; devuelve `null` si la herramienta es otra.
  static Future<ToolOutcome?> tryDelegate({
    required BotDefinition parentBot,
    required ToolCall call,
    required BotAgentDispatcher dispatcher,
    required bool ownerInitiated,
    required int depth,
    required Set<String> visitedBotIds,
    BotCancellationToken? cancelToken,
  }) async {
    if (call.tool != toolName) return null;
    if (depth >= maxDepth) {
      return const ToolOutcome(
        verdict: PolicyVerdict.denied,
        feedback: 'Delegación bloqueada: se alcanzó el límite máximo de profundidad ($maxDepth).',
        executionStatus: ToolExecutionStatus.failed,
      );
    }
    final targetKey = (call.args?['bot'] ?? call.args?['target'] ?? '').toString().trim().toLowerCase();
    final task = (call.args?['task'] ?? call.textArg ?? '').toString().trim();
    if (targetKey.isEmpty || task.isEmpty) {
      return const ToolOutcome(
        verdict: PolicyVerdict.denied,
        feedback: 'bot.delegate requiere {"bot":"<alias o nombre>","task":"<subtarea>"}.',
        executionStatus: ToolExecutionStatus.failed,
      );
    }

    final bots = await BotRepository.instance.listBots();
    final target = bots.where((b) => b.id.toLowerCase() == targetKey).firstOrNull ??
        bots.where((b) => b.name.toLowerCase().contains(targetKey)).firstOrNull;
    if (target == null || !target.enabled) {
      return ToolOutcome(
        verdict: PolicyVerdict.denied,
        feedback: 'Bot destino "$targetKey" no encontrado o desactivado.',
        executionStatus: ToolExecutionStatus.failed,
      );
    }
    if (target.id == parentBot.id || visitedBotIds.contains(target.id)) {
      return ToolOutcome(
        verdict: PolicyVerdict.denied,
        feedback: 'Delegación cíclica bloqueada hacia "${target.name}".',
        executionStatus: ToolExecutionStatus.failed,
      );
    }

    final childEvent = BotEvent(
      id: 'delegate_${DateTime.now().millisecondsSinceEpoch}',
      type: BotEventType.message,
      channel: 'terminal',
      senderId: 'delegate:${parentBot.id}',
      senderName: parentBot.name,
      payload: {
        'text': task,
        'delegation_depth': depth + 1,
        'visited_bots': [...visitedBotIds, parentBot.id, target.id],
      },
      timestamp: DateTime.now(),
    );
    final res = await dispatcher.dispatch(
      bot: target,
      event: childEvent,
      ownerInitiated: ownerInitiated,
      cancelToken: cancelToken,
    );
    return ToolOutcome(
      verdict: PolicyVerdict.allow,
      feedback: '[Delegado a ${target.name}] ${res.responseMessage.trim()}',
      executionStatus: res.isSuccess ? ToolExecutionStatus.completed : ToolExecutionStatus.failed,
    );
  }
}
