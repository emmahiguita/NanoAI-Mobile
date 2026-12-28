// bot_react_llm_caller.dart — Invocación resiliente del LLM local/nube para el bucle ReAct.
// QUÉ HACE: Ejecuta [LLMEngineClient.generate] con recuperación automática ante desbordamiento
//   de ventana de contexto (`CONTEXT_CAPACITY_EXCEEDED`) en modelos móviles compactos.
// CÓMO FUNCIONA: Intenta el prompt ReAct completo; si el runtime local (ej. LiteRT-LM ekv1280)
//   rechaza el tamaño, reconstruye un prompt compacto con identidad breve, observaciones recortadas
//   y el mensaje del usuario, reduciendo `maxTokens` para completar la inferencia offline.
// POR QUÉ EXISTE: Evita fallos en modelos locales ligeros (< 1B) sin inflar `bot_react_runner.dart`.
library;

import '../../../../core/services/llm_engine_client.dart';
import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_event.dart';
import '../execution/agent_tool_dispatcher.dart';
import '../execution/tool_registry.dart' show PolicyVerdict;
import 'bot_conversational_prompt_builder.dart';
import 'bot_execution_context.dart';
import 'bot_execution_result.dart';

/// Ejecuta llamadas LLM del ciclo ReAct tolerando ventanas de contexto reducidas.
abstract final class BotReactLlmCaller {
  static const int _compactObsLimit = 360;
  static const Duration _stepTimeout = Duration(seconds: 45);
  static const Duration _compactTimeout = Duration(seconds: 30);

  /// Genera respuesta con el prompt completo o degrada de forma segura a prompt compacto.
  static Future<LLMResult> generate({
    required LLMEngineClient engine,
    required BotDefinition bot,
    required BotExecutionContext context,
    required String fullPrompt,
    required String userText,
    List<String> observations = const [],
    double temperature = 0.25,
    int maxTokens = 384,
  }) async {
    try {
      return await engine
          .generate(prompt: fullPrompt, temperature: temperature, maxTokens: maxTokens)
          .timeout(_stepTimeout);
    } on LLMEngineException catch (err) {
      if (!err.message.contains('CONTEXT_CAPACITY_EXCEEDED')) rethrow;
      context.log('Ventana de contexto excedida en modelo compacto; reintentando con prompt breve.');
      final compact = buildCompactPrompt(bot: bot, userText: userText, observations: observations);
      return engine
          .generate(prompt: compact, temperature: temperature, maxTokens: 220)
          .timeout(_compactTimeout);
    }
  }

  /// Construye un prompt breve (< 250 tokens) compatible con modelos LiteRT `ekv1280`.
  static String buildCompactPrompt({
    required BotDefinition bot,
    required String userText,
    List<String> observations = const [],
  }) {
    final buf = StringBuffer()
      ..writeln('Eres ${bot.name}. Responde en español, claro, preciso y defensivo.')
      ..writeln('Usuario: ${userText.trim()}');
    if (observations.isNotEmpty) {
      final last = observations.last;
      final clipped = last.length > _compactObsLimit
          ? '${last.substring(0, _compactObsLimit)}...'
          : last;
      buf.writeln('Evidencia: $clipped');
    }
    buf.write('Respuesta breve:');
    return buf.toString();
  }

  /// Valida calidad si no hubo herramientas; si hubo herramientas preserva el informe técnico.
  static BotExecutionResult finalizeAnswer({
    required BotDefinition bot,
    required BotEvent event,
    required BotExecutionContext context,
    required String rawText,
    required String answer,
    required List<String> executedTools,
    required List<ToolOutcome> toolOutcomes,
  }) {
    if (executedTools.isEmpty) {
      final rejection = BotConversationalPromptBuilder.validateReply(
        bot: bot,
        input: rawText,
        reply: answer,
      );
      if (rejection != null) {
        return BotExecutionResult.error(
          botId: bot.id,
          event: event,
          errorMessage: 'Respuesta retenida por control de calidad ($rejection).',
          durationMs: context.elapsedMs,
        );
      }
      return BotExecutionResult.directReply(
        botId: bot.id,
        event: event,
        reply: answer,
        durationMs: context.elapsedMs,
      );
    }

    return BotExecutionResult(
      botId: bot.id,
      eventId: event.id,
      responseMessage: answer.isEmpty ? toolOutcomes.last.feedback : answer,
      executedTools: executedTools,
      toolOutcomes: toolOutcomes,
      isSuccess: toolOutcomes.any(
        (o) => o.verdict == PolicyVerdict.allow && !o.executionFailed,
      ),
      executionDurationMs: context.elapsedMs,
      reasoningSummary: 'ReAct completado en ${executedTools.length} paso(s).',
    );
  }
}
