// bot_react_parser.dart — Constructor de prompts y parser JSON para el ciclo ReAct de bots.
// QUÉ HACE: Construye el prompt agéntico con las herramientas RBAC autorizadas del bot y
//   parsea cada respuesta del LLM en una decisión tipada ([ToolCall] o respuesta final).
// CÓMO FUNCIONA: Combina identidad/tono/políticas de [BotConversationalPromptBuilder] con el
//   catálogo filtrado por [BotCapabilityRouter], agrega observaciones de pasos previos y extrae
//   objetos JSON balanceados (con o sin bloques Markdown) normalizando sus argumentos.
// POR QUÉ EXISTE: Permite encadenar herramientas en lenguaje natural sin prefijos manuales (< 199L).
library;

import 'dart:convert';
import '../../domain/bot/bot_definition.dart';
import '../execution/tool_call.dart';
import 'bot_capability_router.dart';
import 'bot_conversational_prompt_builder.dart';
import 'bot_react_protocol_builder.dart';

/// Resultado inmutable de interpretar un turno del LLM dentro del bucle ReAct.
final class BotReactDecision {
  final ToolCall? toolCall;
  final String? finalAnswer;

  const BotReactDecision._({this.toolCall, this.finalAnswer});

  const BotReactDecision.call(ToolCall call) : this._(toolCall: call);

  const BotReactDecision.answer(String text) : this._(finalAnswer: text);
}

/// Utilidades puras de construcción de prompt y extracción de acciones ReAct.
abstract final class BotReactParser {
  /// Construye el prompt del paso actual incluyendo capacidades RBAC y observaciones previas.
  static String buildPrompt({
    required BotDefinition bot,
    required BotCapabilityRouter router,
    required String userText,
    Map<String, dynamic> memoryFacts = const {},
    List<Map<String, String>> recentHistory = const [],
    String skillContext = '',
    List<String> observations = const [],
    bool forceFinal = false,
  }) {
    final base = BotConversationalPromptBuilder.build(
      bot: bot,
      userText: userText,
      memoryFacts: memoryFacts,
      recentHistory: recentHistory,
      skillContext: skillContext,
    );
    final tools = router.authorizedTools;
    if (tools.isEmpty && !forceFinal) return base;
    final protocol = forceFinal
        ? 'Ya tienes todas las observaciones necesarias. Responde al usuario en lenguaje natural claro, '
              'resumiendo solo hechos verificados (sin JSON ni bloques de acción).'
        : BotReactProtocolBuilder.build(bot, router, tools);

    final buf = StringBuffer(base)
      ..writeln()
      ..writeln('<PROTOCOLO_REACT>')
      ..writeln(protocol)
      ..writeln('</PROTOCOLO_REACT>');

    if (observations.isNotEmpty) {
      buf
        ..writeln()
        ..writeln('<OBSERVACIONES_VERIFICADAS>');
      for (var i = 0; i < observations.length; i++) {
        buf.writeln('Paso ${i + 1}: ${observations[i]}');
      }
      buf.writeln('</OBSERVACIONES_VERIFICADAS>');
    }
    buf.writeln(
      forceFinal
          ? 'Respuesta final al usuario:'
          : 'Decisión (JSON de acción o respuesta final directa):',
    );
    return buf.toString();
  }

  /// Parsea la salida cruda del LLM a una llamada [ToolCall] o a una respuesta final.
  static BotReactDecision parse(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return const BotReactDecision.answer('');

    final jsonText = _extractJsonObject(clean);
    if (jsonText != null) {
      try {
        final decoded = jsonDecode(jsonText);
        if (decoded is Map) {
          final finalVal = (decoded['final'] ?? decoded['answer'])
              ?.toString()
              .trim();
          if (finalVal != null && finalVal.isNotEmpty) {
            return BotReactDecision.answer(finalVal);
          }
          final action = (decoded['action'] ?? decoded['tool'])
              ?.toString()
              .trim();
          if (action != null && action.isNotEmpty) {
            return BotReactDecision.call(_buildToolCall(action, decoded));
          }
        }
      } catch (_) {
        // Si el JSON está malformado, se trata como texto final sin romper el turno.
      }
    }
    return BotReactDecision.answer(clean);
  }

  /// Construye un [ToolCall] tipado a partir del mapa JSON emitido por el modelo.
  static ToolCall _buildToolCall(String action, Map<dynamic, dynamic> decoded) {
    final rawArgs = decoded['args'] is Map ? decoded['args'] as Map : decoded;
    final args = <String, Object?>{};
    for (final entry in rawArgs.entries) {
      final k = entry.key.toString();
      if (k == 'action' || k == 'tool' || k == 'thought' || k == 'reason')
        continue;
      args[k] = entry.value;
    }
    final text =
        (args['command'] ??
                args['url'] ??
                args['query'] ??
                args['text'] ??
                args['path'] ??
                decoded['text'])
            ?.toString()
            .trim();
    final selector = (args['selector'] ?? decoded['selector'])
        ?.toString()
        .trim();
    return ToolCall(
      tool: action,
      text: (text != null && text.isNotEmpty) ? text : null,
      selector: (selector != null && selector.isNotEmpty) ? selector : null,
      args: args.isEmpty ? null : args,
    );
  }

  /// Extrae el primer objeto JSON `{...}` balanceado dentro de texto libre o bloques ```json.
  static String? _extractJsonObject(String input) {
    final start = input.indexOf('{');
    if (start < 0) return null;
    var depth = 0;
    var inString = false;
    var escaped = false;
    for (var i = start; i < input.length; i++) {
      final ch = input.codeUnitAt(i);
      if (escaped) {
        escaped = false;
        continue;
      }
      if (ch == 92 && inString) {
        escaped = true;
        continue;
      }
      if (ch == 34) {
        inString = !inString;
        continue;
      }
      if (inString) continue;
      if (ch == 123) depth++;
      if (ch == 125) {
        depth--;
        if (depth == 0) return input.substring(start, i + 1);
      }
    }
    return null;
  }
}
