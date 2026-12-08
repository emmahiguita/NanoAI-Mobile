import 'dart:math' as math;

/// Plan de mensajes ya recortado para que el prefill de llama.cpp quepa en el
/// contexto real del motor (`nCtx`). Evita el error `prefill decode failed`
/// cuando el historial crece más que la ventana del modelo.
final class IosGgufPromptPlan {
  const IosGgufPromptPlan({
    required this.system,
    required this.history,
    required this.prompt,
    required this.estimatedTokens,
  });

  /// Contexto de sistema recortado; `null` si no se recibió contexto.
  final String? system;

  /// Historial recortado desde el mensaje más reciente hacia atrás.
  final List<Map<String, String>> history;

  /// Prompt actual; se conserva su cola si hubo que truncarlo.
  final String prompt;

  /// Estimación conservadora de tokens que ocupará el plan completo.
  final int estimatedTokens;
}

/// Presupuesto de tokens para iOS/llama.cpp.
///
/// `nCtx` debe cubrir tres cosas al mismo tiempo: system prompt, historial y
/// la respuesta que se va a generar (`maxTokens`). Si no se reserva espacio
/// para la respuesta, el prefill funciona pero el decode muere al llenar el
/// contexto. La estimación usa 3 caracteres por token a propósito: subestimar
/// tokens es lo que provoca el fallo nativo.
abstract final class IosGgufPromptBudget {
  /// Ventana por defecto del motor GGUF en iPhone/iPad.
  static const int defaultContextWindow = 4096;

  /// Espacio para plantillas de chat, BOS/EOS y tokens especiales.
  static const int _templateReserve = 96;

  /// Sobrecoste por mensaje (rol, separadores y plantilla).
  static const int _messageOverhead = 12;

  /// Caracteres por token usados para estimar de forma conservadora.
  static const int _charsPerToken = 3;

  /// Estima tokens de un texto sin cargar el tokenizer nativo.
  static int estimateTokens(String text) =>
      (text.runes.length / _charsPerToken).ceil() + _messageOverhead;

  /// Recorta system, historial y prompt para que la suma quepa en [contextWindow].
  ///
  /// [maxTokens] se reserva para la generación. El system nunca supera el 30 %
  /// del presupuesto y el prompt siempre recibe el espacio restante, porque es
  /// la intención actual del usuario.
  static IosGgufPromptPlan plan({
    required String prompt,
    String? context,
    List<Map<String, String>>? history,
    required int maxTokens,
    int contextWindow = defaultContextWindow,
  }) {
    final safeMaxTokens = maxTokens
        .clamp(16, contextWindow - _templateReserve - 32)
        .toInt();
    final budget = math.max(64, contextWindow - safeMaxTokens - _templateReserve);
    var remaining = budget;

    String? system;
    final rawSystem = context?.trim();
    if (rawSystem != null && rawSystem.isNotEmpty) {
      final systemBudget = math.max(24, (budget * 0.30).floor());
      system = _truncate(rawSystem, systemBudget, keepTail: false);
      remaining -= estimateTokens(system);
    }

    // Reserva al menos la mitad del espacio restante para el mensaje actual;
    // el historial solo usa lo que sobra.
    final promptReserve = math.max(32, (remaining * 0.5).floor());
    var historyBudget = math.max(0, remaining - promptReserve);
    final kept = <Map<String, String>>[];
    final source = history ?? const <Map<String, String>>[];
    for (var i = source.length - 1; i >= 0 && historyBudget > _messageOverhead; i--) {
      final item = source[i];
      final content = (item['content'] ?? item['text'] ?? '').toString();
      if (content.isEmpty) continue;
      final cost = estimateTokens(content);
      if (cost > historyBudget) break;
      kept.insert(0, <String, String>{...item, 'content': content});
      historyBudget -= cost;
      remaining -= cost;
    }

    final finalPrompt = _truncate(
      prompt,
      math.max(16, remaining),
      keepTail: true,
    );
    var total = finalPrompt.isEmpty ? 0 : estimateTokens(finalPrompt);
    if (system != null) total += estimateTokens(system);
    for (final item in kept) {
      total += estimateTokens(item['content'] ?? '');
    }
    return IosGgufPromptPlan(
      system: system,
      history: kept,
      prompt: finalPrompt,
      estimatedTokens: total,
    );
  }

  /// Recorta por presupuesto de tokens conservando la cabeza (system) o la
  /// cola (pregunta del usuario según [keepTail]).
  static String _truncate(
    String text,
    int tokenBudget, {
    required bool keepTail,
  }) {
    final charBudget = math.max(0, tokenBudget * _charsPerToken - _messageOverhead);
    final runes = text.runes.toList(growable: false);
    if (runes.length <= charBudget) return text;
    if (charBudget <= 1) return '';
    if (keepTail) {
      return '… ${String.fromCharCodes(runes.sublist(runes.length - charBudget))}';
    }
    return '${String.fromCharCodes(runes.sublist(0, charBudget))} …';
  }
}
