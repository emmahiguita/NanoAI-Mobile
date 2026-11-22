import '../../../../core/services/llm_engine_client.dart';
import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_event.dart';
import '../execution/agent_tool_dispatcher.dart';
import '../execution/tool_registry.dart' show PolicyVerdict;
import 'bot_capability_router.dart';
import 'bot_execution_context.dart';
import 'bot_execution_result.dart';

/// QUÉ HACE:
/// Orquesta el ciclo agéntico completo: Evento -> Intención/Herramienta ->
/// Ejecución Gobernada -> Verificación -> Formulación con LLM Local o Tono.
///
/// CÓMO FUNCIONA:
/// 1. Valida que el canal del evento esté habilitado para el bot (o sea `terminal`).
/// 2. Extrae solicitudes explícitas (`payload['tool']`), comandos `@` o intenciones
///    estructuradas (`agy:`, `dom`, `fill:`, `click:`, `url:`, `buscar:`, `linux:`).
/// 3. Ejecuta la herramienta vía [BotCapabilityRouter] o consulta al [LLMEngineClient]
///    activo (`RoutedLlmEngineClient`) para responder con el modelo cargado en Nano.
///
/// POR QUÉ:
/// Cierra AUD-P0-03 para que `bot run <id> <instrucción>` ejecute acciones reales (< 199 líneas).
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

  /// Ejecuta el ciclo agéntico para un evento determinado.
  Future<BotExecutionResult> dispatch({
    required BotDefinition bot,
    required BotEvent event,
    Map<String, dynamic> memoryFacts = const {},
  }) async {
    final context = BotExecutionContext(
      bot: bot,
      event: event,
      memoryFacts: memoryFacts,
    );

    context.log('Inicio de procesamiento para evento ${event.type.name}');
    if (ensureMcpReady != null) {
      try {
        await ensureMcpReady!();
      } catch (_) {}
    }

    // 1. Validar canal habilitado (el canal 'terminal' siempre se permite para pruebas del dueño)
    if (event.channel.isNotEmpty &&
        event.channel != 'terminal' &&
        !bot.channels.contains(event.channel)) {
      context.log('Canal ${event.channel} no habilitado para este bot.');
      return BotExecutionResult.error(
        botId: bot.id,
        event: event,
        errorMessage:
            'El bot ${bot.name} no tiene habilitado el canal ${event.channel}.',
        durationMs: context.elapsedMs,
      );
    }

    // 2. Extraer intención o solicitud de herramienta
    final toolCall = _extractToolCall(event);
    if (toolCall != null) {
      context.log('Solicitud de herramienta detectada: ${toolCall.tool}');
      return _executeToolFlow(bot, event, context, toolCall);
    }

    // 3. Flujo conversacional con motor LLM activo o fallback determinista
    return _executeConversationalFlow(bot, event, context);
  }

  /// Ejecuta una llamada a herramienta con verificación de seguridad RBAC.
  Future<BotExecutionResult> _executeToolFlow(
    BotDefinition bot,
    BotEvent event,
    BotExecutionContext context,
    ToolCall call,
  ) async {
    final router = BotCapabilityRouter(bot: bot, dispatcher: toolDispatcher);
    final outcome = await router.executeTool(call);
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

  /// Procesa una respuesta conversacional usando el modelo activo en NanoRuntime si está listo.
  Future<BotExecutionResult> _executeConversationalFlow(
    BotDefinition bot,
    BotEvent event,
    BotExecutionContext context,
  ) async {
    final rawText = event.textContent.trim();
    context.log('Procesando respuesta conversacional (${bot.tone.warmth.name})');

    final engine = llmEngine;
    if (rawText.isNotEmpty && engine != null) {
      try {
        final online = await engine.isOnline(
          attempts: 1,
          requestTimeout: const Duration(seconds: 2),
        );
        if (online) {
          var systemPrompt =
              'Eres ${bot.name} (${bot.role.label}). Objetivo: ${bot.goal}. '
              'Responde en español de forma clara y concisa.';
          if (skillContextSource != null) {
            try {
              final skillCtx = (await skillContextSource!(rawText)).trim();
              if (skillCtx.isNotEmpty) {
                systemPrompt = '$systemPrompt\n\n$skillCtx';
              }
            } catch (_) {}
          }
          final res = await engine.generate(
            prompt: '$systemPrompt\n\nUsuario: $rawText\nAsistente:',
            maxTokens: 256,
          );
          if (res.text.trim().isNotEmpty) {
            return BotExecutionResult.directReply(
              botId: bot.id,
              event: event,
              reply: res.text.trim(),
              durationMs: context.elapsedMs,
            );
          }
        }
      } catch (_) {}
    }

    final reply = rawText.isNotEmpty
        ? 'Atendido por ${bot.name} (${bot.role.label}): $rawText'
        : 'Hola, soy ${bot.name}. ¿En qué te puedo ayudar hoy?';

    return BotExecutionResult.directReply(
      botId: bot.id,
      event: event,
      reply: reply,
      durationMs: context.elapsedMs,
    );
  }

  /// Identifica si el evento requiere invocar una herramienta explícita o por intención.
  ToolCall? _extractToolCall(BotEvent event) {
    final payload = event.payload;
    if (payload.containsKey('tool')) {
      final args = payload['args'];
      return ToolCall(tool: payload['tool']?.toString() ?? '', args: args is Map<String, Object?> ? args : null);
    }
    final text = event.textContent.trim();
    if (text.isEmpty) return null;
    final lower = text.toLowerCase();
    if (lower == 'dom' || lower == '@dom' || lower == 'browser.inspect_dom' || lower.startsWith('inspecciona dom')) {
      return const ToolCall(tool: 'browser.inspect_dom');
    }
    if (lower.startsWith('@agy ') || lower.startsWith('agy ') || lower.startsWith('agy:')) {
      final prompt = text.replaceFirst(RegExp(r'^(@?agy:?)\s*', caseSensitive: false), '').trim();
      if (prompt.isNotEmpty) return ToolCall(tool: 'linux.agy', text: prompt);
    }
    if (lower.startsWith('@url ') || lower.startsWith('abre http') || lower.startsWith('abrir http')) {
      final match = RegExp(r'https?://\S+', caseSensitive: false).firstMatch(text);
      final url = match?.group(0) ?? text.split(RegExp(r'\s+')).last;
      return ToolCall(tool: 'browser.navigate', text: url);
    }
    if (lower.startsWith('@buscar ') || lower.startsWith('busca ') || lower.startsWith('buscar ')) {
      final q = text.replaceFirst(RegExp(r'^(@?busca[r]?)\s+', caseSensitive: false), '').trim();
      if (q.isNotEmpty) return ToolCall(tool: 'browser.search', text: q);
    }
    if (lower.startsWith('linux:') || lower.startsWith('cmd:')) {
      final cmd = text.substring(text.indexOf(':') + 1).trim();
      if (cmd.isNotEmpty) return ToolCall(tool: 'linux.run', text: cmd);
    }
    return null;
  }
}
