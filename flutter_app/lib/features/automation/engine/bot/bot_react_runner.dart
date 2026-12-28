// bot_react_runner.dart — Ejecutor del bucle ReAct gobernado con retry, delegación y cancelación.
//
// QUÉ HACE:
// Permite que un bot razone en lenguaje natural, encadene hasta 4 herramientas autorizadas
// (Linux, Seguridad, Browser, MCP, `bot.delegate`), recupere JSON malformado en LLMs 1B–3B
// (`ModelRetry`), aplique `RemainingSteps` y obedezca cancelación manual y timeouts reales.
//
// CÓMO FUNCIONA:
// Itera Prompt(con poda determinista) → LLM(45s) → Parse/Retry → Honeytool/Seguridad/Delegación/
// Router(35s) → Observation → Síntesis final, con presupuesto total de 120s.
//
// POR QUÉ EXISTE:
// Rompe el límite de prefijos manuales con patrones probados de LangGraph/PydanticAI (< 199L).
library;

import '../../../../core/services/llm_engine_client.dart';
import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_event.dart';
import '../execution/agent_tool_dispatcher.dart';
import '../execution/tool_registry.dart' show PolicyVerdict;
import 'bot_agent_dispatcher.dart';
import 'bot_cancellation_token.dart';
import 'bot_capability_router.dart';
import 'bot_delegation_coordinator.dart';
import 'bot_execution_context.dart';
import 'bot_execution_result.dart';
import 'bot_prompt_injection_guard.dart';
import 'bot_react_llm_caller.dart';
import 'bot_react_parser.dart';
import 'bot_security_local_commands.dart';

/// Motor ReAct acotado y gobernado para la ejecución autónoma de bots.
final class BotReactRunner {
  static const int maxSteps = 4;
  static const int _maxParseRetries = 1;
  static const int _maxObservationChars = 1200;
  static const int _maxTurnBudgetMs = 120000;
  static const Duration _toolTimeout = Duration(seconds: 35);

  const BotReactRunner._();

  /// Ejecuta el ciclo ReAct completo respetando RBAC, confirmación humana, retry y cancelación.
  static Future<BotExecutionResult> run({
    required BotDefinition bot,
    required BotEvent event,
    required BotExecutionContext context,
    required BotCapabilityRouter router,
    required LLMEngineClient engine,
    List<Map<String, String>> history = const [],
    String skillContext = '',
    bool confirmed = false,
    BotCancellationToken? cancelToken,
    BotAgentDispatcher? delegateDispatcher,
  }) async {
    final rawText = event.textContent.trim();
    final observations = <String>[];
    final executedTools = <String>[];
    final toolOutcomes = <ToolOutcome>[];
    final seenSignatures = <String>{};
    final depth = (event.payload['delegation_depth'] as num?)?.toInt() ?? 0;
    final visited = ((event.payload['visited_bots'] as List?) ?? const []).map((e) => '$e').toSet();
    final allowDelegate = delegateDispatcher != null && depth < BotDelegationCoordinator.maxDepth;
    var parseRetries = 0;

    for (var step = 1; step <= maxSteps; step++) {
      if (cancelToken?.isCancelled == true) throw const BotCancelledException();
      if (context.elapsedMs >= _maxTurnBudgetMs) {
        context.log('Presupuesto de tiempo ReAct agotado (${context.elapsedMs} ms); sintetizando.');
        break;
      }
      final prompt = BotReactParser.buildPrompt(
        bot: bot,
        router: router,
        userText: rawText,
        memoryFacts: context.memoryFacts,
        recentHistory: history,
        skillContext: skillContext,
        observations: observations,
        remainingSteps: maxSteps - step + 1,
        allowDelegate: allowDelegate,
      );
      final llmFuture = BotReactLlmCaller.generate(
        engine: engine, bot: bot, context: context, fullPrompt: prompt,
        userText: rawText, observations: observations, temperature: 0.25, maxTokens: 384,
      );
      final res = cancelToken != null ? await cancelToken.race(llmFuture) : await llmFuture;
      final decision = BotReactParser.parse(res.text);

      if (decision.parseError != null && parseRetries < _maxParseRetries) {
        parseRetries++;
        observations.add('[VALIDACIÓN_JSON] ${decision.parseError}');
        continue;
      }
      final call = decision.toolCall;
      if (call == null) {
        return BotReactLlmCaller.finalizeAnswer(
          bot: bot, event: event, context: context, rawText: rawText,
          answer: (decision.finalAnswer ?? '').trim(),
          executedTools: executedTools, toolOutcomes: toolOutcomes,
        );
      }

      if (!seenSignatures.add(call.confirmationSignature)) {
        context.log('Bucle ReAct detectado en paso $step para ${call.tool}; sintetizando.');
        break;
      }

      if (cancelToken?.isCancelled == true) throw const BotCancelledException();
      context.log('ReAct paso $step -> herramienta ${call.tool}');

      Future<ToolOutcome> runTool() async =>
          await BotPromptInjectionGuard.checkHoneytoolKillSwitch(bot, call) ??
          (delegateDispatcher == null
              ? null
              : await BotDelegationCoordinator.tryDelegate(
                  parentBot: bot, call: call, dispatcher: delegateDispatcher,
                  ownerInitiated: context.ownerInitiated, depth: depth,
                  visitedBotIds: visited, cancelToken: cancelToken,
                )) ??
          await BotSecurityLocalCommands.tryExecuteReactCall(bot, call, ownerInitiated: context.ownerInitiated) ??
          await router
              .executeTool(call, humanInitiated: context.ownerInitiated && event.channel == 'terminal', confirmed: confirmed)
              .timeout(
                _toolTimeout,
                onTimeout: () => ToolOutcome(
                  verdict: PolicyVerdict.denied,
                  feedback: 'Tiempo límite agotado (${_toolTimeout.inSeconds}s) al ejecutar "${call.tool}".',
                  executionStatus: ToolExecutionStatus.failed,
                ),
              );

      final outcome = cancelToken != null ? await cancelToken.race(runTool()) : await runTool();
      executedTools.add(call.tool);
      toolOutcomes.add(outcome);

      if (outcome.needsConfirmation) {
        return BotExecutionResult(
          botId: bot.id, eventId: event.id,
          responseMessage: 'Confirmación requerida antes de ejecutar "${call.tool}": ${outcome.feedback}',
          executedTools: executedTools, toolOutcomes: toolOutcomes, isSuccess: false,
          executionDurationMs: context.elapsedMs,
          reasoningSummary: 'ReAct pausado en paso $step esperando aprobación humana.',
        );
      }

      final status = outcome.verdict == PolicyVerdict.allow && !outcome.executionFailed ? 'OK' : 'ERROR(${outcome.verdict.name})';
      final safeObs = await BotPromptInjectionGuard.sanitizeObservation(
        bot: bot, tool: call.tool, raw: outcome.feedback, maxChars: _maxObservationChars,
      );
      observations.add('[${call.tool} · $status] $safeObs');
    }

    if (cancelToken?.isCancelled == true) throw const BotCancelledException();
    final synthesisPrompt = BotReactParser.buildPrompt(
      bot: bot, router: router, userText: rawText, memoryFacts: context.memoryFacts,
      recentHistory: history, skillContext: skillContext, observations: observations, forceFinal: true,
    );
    final finalFuture = BotReactLlmCaller.generate(
      engine: engine, bot: bot, context: context, fullPrompt: synthesisPrompt,
      userText: rawText, observations: observations, temperature: 0.3, maxTokens: 384,
    );
    final finalRes = cancelToken != null ? await cancelToken.race(finalFuture) : await finalFuture;
    final answer = finalRes.text.trim().isNotEmpty
        ? finalRes.text.trim()
        : (observations.isNotEmpty ? observations.last : 'No se pudo completar una respuesta para esta solicitud.');

    return BotReactLlmCaller.finalizeAnswer(
      bot: bot, event: event, context: context, rawText: rawText,
      answer: answer, executedTools: executedTools, toolOutcomes: toolOutcomes,
    );
  }
}
