import '../../../../core/services/llm_engine_client.dart';
import '../execution/agent_tool_dispatcher.dart';
import '../execution/tool_registry.dart' show PolicyVerdict;
import 'bot_capability_router.dart';
import 'bot_conversational_prompt_builder.dart';
import 'bot_execution_context.dart';
import 'bot_execution_result.dart';
import 'bot_prompt_injection_guard.dart';
import 'bot_security_local_commands.dart';
import 'bot_capture_action.dart';
import 'bot_live_capture_tool.dart';
import 'bot_tool_call_extractor.dart';
import 'bot_conversational_flow.dart';
import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_event.dart';

/// Valida el evento y enruta las órdenes de Studio, terminal y canales del bot
/// a comandos locales, a [BotCapabilityRouter] o al motor conversacional.
class BotAgentDispatcher {
  final AgentToolDispatcher? toolDispatcher;
  final LLMEngineClient? llmEngine;
  final Future<void> Function()? ensureMcpReady;
  final Future<String> Function(String query)? skillContextSource;

  const BotAgentDispatcher({
    this.toolDispatcher,
    this.llmEngine,
    this.ensureMcpReady,
    this.skillContextSource,
  });

  /// Valida el evento antes de ejecutar comandos. Solo una entrada local del
  /// dueño puede indicar [ownerInitiated] o repetir una captura aprobada.
  Future<BotExecutionResult> dispatch({
    required BotDefinition bot,
    required BotEvent event,
    Map<String, dynamic> memoryFacts = const {},
    List<Map<String, String>> recentHistory = const [],
    bool confirmed = false,
    bool ownerInitiated = false,
  }) async {
    final context = BotExecutionContext(
      bot: bot,
      event: event,
      memoryFacts: memoryFacts,
      ownerInitiated: ownerInitiated,
    );
    context.log('Inicio de procesamiento para evento ${event.type.name}');
    if (!bot.enabled) {
      return _err(bot, event, context, 'El bot está desactivado.');
    }

    // 1. Validar canal habilitado (el canal 'terminal' siempre se permite para pruebas del dueño)
    if (event.channel.isNotEmpty &&
        event.channel != 'terminal' &&
        !bot.channels.contains(event.channel)) {
      context.log('Canal ${event.channel} no habilitado para este bot.');
      return _err(
        bot,
        event,
        context,
        'El bot ${bot.name} no tiene habilitado el canal ${event.channel}.',
      );
    }

    // 2. Escudo anti-prompt-injection sobre entradas externas antes de enrutar al LLM
    final guardVerdict = BotPromptInjectionGuard.inspect(event.textContent);
    if (guardVerdict.blocked) {
      context.log(
        'BotPromptInjectionGuard bloqueó entrada: ${guardVerdict.category}',
      );
      return _err(bot, event, context, guardVerdict.reason);
    }

    return BotSecurityLocalCommands.runWithGovernance(
      bot: bot,
      text: event.textContent,
      ownerInitiated: ownerInitiated,
      replayPending:
          confirmed &&
          ownerInitiated &&
          BotCaptureAction.isPending(event.payload['pending_call']),
      dispatchRemote: () =>
          _dispatchEvent(bot, event, context, recentHistory, confirmed),
    );
  }

  /// Resuelve las llamadas explícitas y conserva el historial para el modelo.
  Future<BotExecutionResult> _dispatchEvent(
    BotDefinition bot,
    BotEvent event,
    BotExecutionContext context,
    List<Map<String, String>> recentHistory,
    bool confirmed,
  ) async {
    final toolCall = BotToolCallExtractor.extract(event);
    if (toolCall != null) {
      context.log('Solicitud de herramienta detectada: ${toolCall.tool}');
      if (!context.ownerInitiated && toolCall.tool.startsWith('security.')) {
        return _err(
          bot,
          event,
          context,
          'Esta auditoría requiere una orden local del dueño.',
        );
      }
      final capture = await BotLiveCaptureTool.confirmPending(
        bot,
        event,
        toolCall,
        approvedByOwner: context.ownerInitiated && confirmed,
      );
      if (capture != null) return capture;
    }
    if (ensureMcpReady != null) {
      try {
        await ensureMcpReady!();
      } catch (_) {}
    }
    if (toolCall != null) {
      return _executeToolFlow(
        bot,
        event,
        context,
        toolCall,
        confirmed: confirmed,
      );
    }

    // 3. Flujo conversacional o ReAct autónomo con motor LLM activo y continuidad de historial
    final history = recentHistory.isNotEmpty
        ? recentHistory
        : BotConversationalPromptBuilder.extractPayloadHistory(event.payload);
    return BotConversationalFlow.run(
      bot: bot,
      event: event,
      context: context,
      llmEngine: llmEngine,
      toolDispatcher: toolDispatcher,
      skillContextSource: skillContextSource,
      history: history,
      confirmed: confirmed,
    );
  }

  /// Ejecuta una llamada a herramienta con verificación de seguridad RBAC y confirmación.
  Future<BotExecutionResult> _executeToolFlow(
    BotDefinition bot,
    BotEvent event,
    BotExecutionContext context,
    ToolCall call, {
    bool confirmed = false,
  }) async {
    final router = BotCapabilityRouter(bot: bot, dispatcher: toolDispatcher);
    final outcome = await router.executeTool(
      call,
      humanInitiated: context.ownerInitiated && event.channel == 'terminal',
      confirmed: confirmed,
    );
    context.log('Herramienta ejecutada. Veredicto: ${outcome.verdict.name}');

    final isSuccess =
        outcome.verdict == PolicyVerdict.allow && !outcome.executionFailed;
    final message = isSuccess
        ? 'Acción completada: ${outcome.feedback}'
        : 'No fue posible completar la acción: ${outcome.feedback}';

    return BotExecutionResult(
      botId: bot.id,
      eventId: event.id,
      responseMessage: message,
      executedTools: [call.tool],
      toolOutcomes: [outcome],
      isSuccess: isSuccess,
      executionDurationMs: context.elapsedMs,
      reasoningSummary: 'Ejecución de herramienta ${call.tool} finalizada.',
    );
  }

  /// Construye un resultado de error estandarizado con la latencia real medida.
  BotExecutionResult _err(
    BotDefinition bot,
    BotEvent event,
    BotExecutionContext ctx,
    String msg,
  ) => BotExecutionResult.error(
    botId: bot.id,
    event: event,
    errorMessage: msg,
    durationMs: ctx.elapsedMs,
  );
}
