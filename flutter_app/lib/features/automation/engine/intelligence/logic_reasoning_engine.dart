import 'logic_formula_parser.dart';

/// Resultado del análisis lógico sobre una expresión booleana o un documento.
final class LogicEvaluationResult {
  final bool ok;
  final String summary;
  final List<String> rulesDetected;
  final List<String> contradictions;
  final List<String> truthTableRows;

  const LogicEvaluationResult({
    required this.ok,
    required this.summary,
    this.rulesDetected = const [],
    this.contradictions = const [],
    this.truthTableRows = const [],
  });
}

/// Motor lógico determinista: evalúa fórmulas proposicionales y extrae reglas
/// condicionales, obligaciones, prohibiciones y contradicciones en documentos.
final class LogicReasoningEngine {
  const LogicReasoningEngine();

  static final _conditionalRegex = RegExp(
    r'\bsi\s+([^.;\n]{4,100}?)\s*(?:,|\bentonces\b)\s*([^.;\n]{4,100})',
    caseSensitive: false,
  );
  static final _obligationRegex = RegExp(
    r'\b(?:debe|deberá|es obligatorio|tiene que|requiere)\b[^.;\n]{3,90}',
    caseSensitive: false,
  );
  static final _prohibitionRegex = RegExp(
    r'\b(?:prohibido|no debe|no podrá|no está permitido|queda vetado|nunca)\b[^.;\n]{3,90}',
    caseSensitive: false,
  );

  /// Evalúa una fórmula lógica booleana con variables opcionales (`A=true, B=false`)
  /// o genera su tabla de verdad si hay hasta 4 variables.
  LogicEvaluationResult evaluateFormula(
    String formula, {
    Map<String, bool> bindings = const {},
  }) {
    final trimmed = formula.trim();
    if (trimmed.isEmpty) {
      return const LogicEvaluationResult(
        ok: false,
        summary: 'Fórmula lógica vacía.',
      );
    }
    try {
      final tokens = LogicFormulaParser.tokenize(trimmed);
      final vars = tokens
          .where((t) => RegExp(r'^[A-Za-z][A-Za-z0-9_]*$').hasMatch(t))
          .where((t) =>
              !LogicFormulaParser.keywords.contains(t.toUpperCase()) &&
              t.toUpperCase() != 'TRUE' &&
              t.toUpperCase() != 'FALSE')
          .toSet()
          .toList()
        ..sort();

      if (bindings.isNotEmpty || vars.isEmpty) {
        final result = LogicFormulaParser(tokens, bindings).parseIff();
        return LogicEvaluationResult(
          ok: true,
          summary: '$trimmed => ${result ? "VERDADERO (true)" : "FALSO (false)"}',
        );
      }

      if (vars.length > 4) {
        return LogicEvaluationResult(
          ok: false,
          summary: 'Demasiadas variables (${vars.length}) para tabla de verdad sin asignaciones.',
        );
      }

      final rows = <String>[];
      final count = 1 << vars.length;
      var trueCount = 0;
      for (var mask = 0; mask < count; mask++) {
        final env = <String, bool>{};
        for (var i = 0; i < vars.length; i++) {
          env[vars[i]] = (mask & (1 << (vars.length - 1 - i))) != 0;
        }
        final res = LogicFormulaParser(tokens, env).parseIff();
        if (res) trueCount++;
        final assign = vars.map((v) => '$v=${env[v]! ? "V" : "F"}').join(', ');
        rows.add('$assign => ${res ? "V" : "F"}');
      }
      final classification = trueCount == count
          ? 'Tautología (siempre verdadera)'
          : (trueCount == 0 ? 'Contradicción (siempre falsa)' : 'Contingencia');
      return LogicEvaluationResult(
        ok: true,
        summary: '$trimmed -> $classification ($trueCount/$count verdaderas).',
        truthTableRows: rows,
      );
    } catch (e) {
      return LogicEvaluationResult(
        ok: false,
        summary: 'Error al parsear fórmula lógica: $e',
      );
    }
  }

  /// Analiza reglas `si..entonces`, obligaciones, prohibiciones y contradicciones en texto.
  LogicEvaluationResult analyzeText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return const LogicEvaluationResult(
        ok: false,
        summary: 'Documento vacío para análisis lógico.',
      );
    }

    final rules = <String>[];
    for (final m in _conditionalRegex.allMatches(trimmed)) {
      rules.add('SI (${m.group(1)!.trim()}) ENTONCES (${m.group(2)!.trim()})');
      if (rules.length >= 10) break;
    }

    final obligations = _obligationRegex
        .allMatches(trimmed)
        .map((m) => m.group(0)!.trim())
        .toSet()
        .take(8)
        .toList();
    final prohibitions = _prohibitionRegex
        .allMatches(trimmed)
        .map((m) => m.group(0)!.trim())
        .toSet()
        .take(8)
        .toList();

    final contradictions = _detectDirectContradictions(obligations, prohibitions);
    final summary =
        'Lógica documental: ${rules.length} reglas condicionales, '
        '${obligations.length} obligaciones, ${prohibitions.length} prohibiciones, '
        '${contradictions.length} posibles contradicciones.';

    return LogicEvaluationResult(
      ok: true,
      summary: summary,
      rulesDetected: [
        ...rules,
        ...obligations.map((o) => 'OBLIGACIÓN: $o'),
        ...prohibitions.map((p) => 'PROHIBICIÓN: $p'),
      ],
      contradictions: contradictions,
    );
  }

  static List<String> _detectDirectContradictions(
    List<String> obligations,
    List<String> prohibitions,
  ) {
    final out = <String>[];
    for (final ob in obligations) {
      final obTokens = _contentTokens(ob);
      for (final pr in prohibitions) {
        final overlap = obTokens.intersection(_contentTokens(pr));
        if (overlap.length >= 2) {
          out.add(
            'Tensión normativa sobre [${overlap.take(4).join(', ')}]: "$ob" vs "$pr"',
          );
        }
      }
    }
    return out;
  }

  static Set<String> _contentTokens(String text) => text
      .toLowerCase()
      .split(RegExp(r'[^a-záéíóúñ0-9]+'))
      .where((w) => w.length >= 4)
      .toSet();
}
