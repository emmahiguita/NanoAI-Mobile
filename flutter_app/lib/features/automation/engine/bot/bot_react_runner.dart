// bot_react_runner.dart — Ejecutor del bucle ReAct gobernado para bots de Nano Mobile.
// QUÉ HACE: Permite que un bot razone en lenguaje natural, elija y encadene hasta 4 herramientas
//   autorizadas (Alpine Linux, Auditoría Web, Browser, Documentos, MCP) y sintetice una respuesta.
// CÓMO FUNCIONA: Itera Thought/JSON -> [BotCapabilityRouter.executeTool] (RBAC + PolicyEngine) ->
//   Observation -> LLM. Detiene ciclos repetitivos y pausa de forma segura ante confirmación humana.
// POR QUÉ EXISTE: Rompe el límite de prefijos manuales sin sacrificar gobernanza ni seguridad (< 199L).
library;

import '../../../../core/services/llm_engine_client.dart';
import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_event.dart';
import '../execution/agent_tool_dispatcher.dart';
import '../execution/tool_registry.dart' show PolicyVerdict;
import 'bot_capability_router.dart';
import 'bot_execution_context.dart';
import 'bot_execution_result.dart';
import 'bot_prompt_injection_guard.dart';
import 'bot_react_llm_caller.dart';
import 'bot_react_parser.dart';
import 'bot_security_local_commands.dart';

/// Motor ReAct acotado y gobernado para la ejecución autónoma de bots.
final class BotReactRunner {
  static const int maxSteps = 4;
  static const int _maxObservationChars = 1200;

  const BotReactRunner._();

  /// Ejecuta el ciclo ReAct completo respetando RBAC, confirmación humana y detección de bucles.
  static Future<BotExecutionResult> run({
    required BotDefinition bot,
    required BotEvent event,
    required BotExecutionContext context,
    required BotCapabilityRouter router,
    required LLMEngineClient engine,
    List<Map<String, String>> history = const [],
    String skillContext = '',
    bool confirmed = false,
  }) async {
    final rawText = event.textContent.trim();
    final observations = <String>[];
    final executedTools = <String>[];
    final toolOutcomes = <ToolOutcome>[];
    final seenSignatures = <String>{};

    for (var step = 1; step <= maxSteps; step++) {
      final prompt = BotReactParser.buildPrompt(
        bot: bot,
        router: router,
        userText: rawText,
        memoryFacts: context.memoryFacts,
        recentHistory: history,
        skillContext: skillContext,
        observations: observations,
      );
      final res = await BotReactLlmCaller.generate(
        engine: engine,
        bot: bot,
        context: context,
        fullPrompt: prompt,
        userText: rawText,
        observations: observations,
        temperature: 0.25,
        maxTokens: 384,
      );
      final decision = BotReactParser.parse(res.text);

      final call = decision.toolCall;
      if (call == null) {
        return BotReactLlmCaller.finalizeAnswer(
          bot: bot,
          event: event,
          context: context,
          rawText: rawText,
          answer: (decision.finalAnswer ?? '').trim(),
          executedTools: executedTools,
          toolOutcomes: toolOutcomes,
        );
      }

      // Evita bucles infinitos si el modelo intenta repetir la misma llamada exacta.
      final signature = call.confirmationSignature;
      if (!seenSignatures.add(signature)) {
        context.log(
          'Bucle ReAct detectado en paso $step para ${call.tool}; sintetizando.',
        );
        break;
      }

      context.log('ReAct paso $step -> herramienta ${call.tool}');
      final outcome =
          await BotPromptInjectionGuard.checkHoneytoolKillSwitch(bot, call) ??
          await BotSecurityLocalCommands.tryExecuteReactCall(
            bot,
            call,
            ownerInitiated: context.ownerInitiated,
          ) ??
          await router.executeTool(
            call,
            humanInitiated:
                context.ownerInitiated && event.channel == 'terminal',
            confirmed: confirmed,
          );
      executedTools.add(call.tool);
      toolOutcomes.add(outcome);

      // Si la política exige confirmación humana, pausamos y exponemos el pendiente a la UI.
      if (outcome.needsConfirmation) {
        return BotExecutionResult(
          botId: bot.id,
          eventId: event.id,
          responseMessage:
              'Confirmación requerida antes de ejecutar "${call.tool}": ${outcome.feedback}',
          executedTools: executedTools,
          toolOutcomes: toolOutcomes,
          isSuccess: false,
          executionDurationMs: context.elapsedMs,
          reasoningSummary:
              'ReAct pausado en paso $step esperando aprobación humana.',
        );
      }

      final status =
          outcome.verdict == PolicyVerdict.allow && !outcome.executionFailed
          ? 'OK'
          : 'ERROR(${outcome.verdict.name})';
      final safeObs = await BotPromptInjectionGuard.sanitizeObservation(
        bot: bot,
        tool: call.tool,
        raw: outcome.feedback,
        maxChars: _maxObservationChars,
      );
      observations.add('[${call.tool} · $status] $safeObs');
    }

    // Síntesis final obligatoria tras agotar pasos o cortar un bucle repetitivo.
    final synthesisPrompt = BotReactParser.buildPrompt(
      bot: bot,
      router: router,
      userText: rawText,
      memoryFacts: context.memoryFacts,
      recentHistory: history,
      skillContext: skillContext,
      observations: observations,
      forceFinal: true,
    );
    final finalRes = await BotReactLlmCaller.generate(
      engine: engine,
      bot: bot,
      context: context,
      fullPrompt: synthesisPrompt,
      userText: rawText,
      observations: observations,
      temperature: 0.3,
      maxTokens: 384,
    );
    final fallbackText = observations.isNotEmpty
        ? observations.last
        : 'No se pudo completar una respuesta para esta solicitud.';
    final answer = finalRes.text.trim().isNotEmpty
        ? finalRes.text.trim()
        : fallbackText;

    return BotReactLlmCaller.finalizeAnswer(
      bot: bot,
      event: event,
      context: context,
      rawText: rawText,
      answer: answer,
      executedTools: executedTools,
      toolOutcomes: toolOutcomes,
    );
  }
}
