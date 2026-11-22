// chat_needle_turn_router.dart — Enrutador de turnos mediante Needle 3 y Safety Gateway.
// QUÉ HACE: Enruta intenciones de usuario hacia Needle 3 para tool calling y despacho seguro.
// CÓMO FUNCIONA: Consulta NanoIntentOrchestrator; si extrae herramientas, las valida con Safety Gateway y ejecuta.
// POR QUÉ: Permite que WhatsApp, Telegram, Instagram y Browser se ejecuten de forma real sin pasar por el LLM cloud.
library;

import 'package:nanoai/core/intelligence/intent_router/nano_intent_router.dart';
import 'package:nanoai/core/models/chat_models.dart';
import 'package:nanoai/core/services/llm_engine_client.dart';
import 'package:nanoai/features/automation/application/automation_coordinator.dart';
import 'package:nanoai/features/automation/application/automation_feedback_presenter.dart';
import 'package:nanoai/features/automation/domain/automation_goal.dart';
import 'package:nanoai/features/automation/engine/execution/agent_tool_dispatcher.dart';
import '../domain/chat_turn_route_result.dart';

class ChatNeedleTurnRouter {
  const ChatNeedleTurnRouter();

  static final _orchestrator = NanoIntentOrchestrator();

  Future<ChatTurnRouteResult?> tryRoute({
    required String text,
    required AutomationCoordinator coordinator,
    LLMEngineClient? engine,
  }) async {
    final clean = text.trim();
    if (clean.isEmpty) return null;

    final outcome = await _orchestrator.processUserPrompt(clean, engine: engine);

    // Si es conversacional o no extrajo llamadas, permite que el LLM general responda.
    if (outcome.domain == NanoIntentDomain.generalLlm || outcome.needleResult.isEmpty) {
      return null;
    }

    final decision = outcome.decision;
    if (decision != null && decision.type == GatewayDecisionType.requestClarification) {
      return ChatTurnRouteResult.completed(
        ChatMessage(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          sender: MessageSender.ai,
          text: decision.reason,
          timestamp: DateTime.now(),
          status: MessageStatus.sent,
        ),
      );
    }

    // Convertir llamadas de Needle a ToolCall de Nano
    final toolCalls = outcome.needleResult.functionCalls.map((fc) {
      final name = fc['name'] as String? ?? 'unknown';
      final args = (fc['arguments'] as Map<String, dynamic>?) ?? {};
      return ToolCall(tool: name, args: args);
    }).toList();

    if (toolCalls.isEmpty) return null;

    // Despacho real en el motor de automatización
    final result = await coordinator.execute(
      AutomationGoal(text: clean),
      plan: toolCalls,
    );

    // Pausa controlada si requiere consentimiento explícito del usuario (R2 / R3)
    if (result.isPaused && result.confirmation != null) {
      return ChatTurnRouteResult.pausePlan(
        plan: toolCalls,
        pauseIndex: result.pauseIndex,
        confirmation: result.confirmation,
        pauseTool: result.pauseTool,
        pauseDescription: automationUserFacingReason(result.reason),
      );
    }

    // Resultado final completado con feedback visual en el chat
    return ChatTurnRouteResult.completed(
      ChatMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        sender: MessageSender.ai,
        text: automationUserFacingReason(result.reason),
        timestamp: DateTime.now(),
        status: result.isVerifiedSuccess ? MessageStatus.sent : MessageStatus.error,
        source: MessageSource.device,
      ),
    );
  }
}
