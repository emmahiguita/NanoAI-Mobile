import '../../../../core/services/llm_engine_client.dart';
import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_event.dart';
import '../execution/agent_tool_dispatcher.dart';
import 'bot_agent_dispatcher.dart';
import 'bot_cancellation_token.dart';
import 'bot_capability_router.dart';
import 'bot_execution_context.dart';
import 'bot_execution_result.dart';
import 'bot_knowledge_and_portability.dart';
import 'bot_policy_helpers.dart';
import 'bot_react_runner.dart';

/// Aísla el flujo conversacional/ReAct del despacho de eventos y su gobernanza.
abstract final class BotConversationalFlow {
  /// Consulta el motor activo y ejecuta ReAct con capacidades RBAC e historial.
  static Future<BotExecutionResult> run({
    required BotDefinition bot,
    required BotEvent event,
    required BotExecutionContext context,
    required LLMEngineClient? llmEngine,
    required AgentToolDispatcher? toolDispatcher,
    required Future<String> Function(String query)? skillContextSource,
    List<Map<String, String>> history = const [],
    bool confirmed = false,
    BotCancellationToken? cancelToken,
    BotAgentDispatcher? delegateDispatcher,
  }) async {
    final rawText = event.textContent.trim();
    final prefModel = bot.preferredModelId;
    context.log(
      prefModel.isEmpty
          ? 'Procesando lenguaje natural (${bot.tone.warmth.name})'
          : 'Procesando lenguaje natural (${bot.tone.warmth.name} · modelo preferido: $prefModel)',
    );
    if (rawText.isEmpty) {
      return _error(
        bot,
        event,
        context,
        'No se recibió contenido de mensaje para responder.',
      );
    }
    final engine = llmEngine;
    if (engine == null) {
      return _error(
        bot,
        event,
        context,
        'El motor de lenguaje no está conectado para ${bot.name}; borrador retenido.',
      );
    }
    try {
      final online = await engine.isOnline(
        attempts: 1,
        requestTimeout: const Duration(seconds: 2),
      );
      if (online) {
        var skillContext = '';
        if (skillContextSource != null) {
          try {
            skillContext = (await skillContextSource(rawText)).trim();
          } catch (_) {}
        }
        final knowledge = await BotKnowledgeAndPortability.loadKnowledgeContext(bot, rawText);
        if (knowledge.isNotEmpty) {
          skillContext = skillContext.isEmpty ? knowledge : '$skillContext\n\n$knowledge';
        }
        return await BotReactRunner.run(
          bot: bot,
          event: event,
          context: context,
          router: BotCapabilityRouter(bot: bot, dispatcher: toolDispatcher),
          engine: engine,
          history: history,
          skillContext: skillContext,
          confirmed: confirmed,
          cancelToken: cancelToken,
          delegateDispatcher: delegateDispatcher,
        );
      }
    } on BotCancelledException {
      return _error(bot, event, context, 'Ejecución cancelada por el usuario.');
    } catch (error) {
      context.log('Error en inferencia conversacional/ReAct: $error');
    }
    return _error(
      bot,
      event,
      context,
      'El modelo local/nube no respondió para ${bot.name}; no se envió respuesta automática.',
    );
  }

  /// Devuelve un fallo uniforme sin inventar una respuesta cuando el motor no responde.
  static BotExecutionResult _error(
    BotDefinition bot,
    BotEvent event,
    BotExecutionContext context,
    String message,
  ) => BotExecutionResult.error(
    botId: bot.id,
    event: event,
    errorMessage: message,
    durationMs: context.elapsedMs,
  );
}
