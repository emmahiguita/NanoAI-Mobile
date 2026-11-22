import 'math_advanced_solver.dart';
import 'math_expression_parser.dart';

/// Resultado estructurado de una evaluación matemática o verificación numérica.
final class MathEvaluationResult {
  final bool ok;
  final String input;
  final double? value;
  final String formatted;
  final String detail;

  const MathEvaluationResult({
    required this.ok,
    required this.input,
    this.value,
    required this.formatted,
    this.detail = '',
  });
}

/// Evaluador matemático determinista para expresiones, porcentajes, ecuaciones
/// lineales (`ax + b = c`) y auditoría aritmética en documentos.
final class MathExpressionEvaluator {
  const MathExpressionEvaluator();

  static final _percentOfRegex = RegExp(
    r'^\s*(-?\d+(?:[.,]\d+)?)\s*%\s*(?:de|of)\s*(-?\d+(?:[.,]\d+)?)\s*$',
    caseSensitive: false,
  );
  static final _linearEqRegex = RegExp(
    r'^\s*(-?\d*(?:[.,]\d+)?)?\s*x\s*([+-]\s*\d+(?:[.,]\d+)?)?\s*=\s*(-?\d+(?:[.,]\d+)?)\s*$',
    caseSensitive: false,
  );
  static final _moneyValueRegex = RegExp(
    r'(?:[\$€]|USD|COP|MXN|EUR)?\s*(-?\d{1,3}(?:[.,]\d{3})*(?:[.,]\d{1,2})?|-?\d+(?:[.,]\d+)?)',
    caseSensitive: false,
  );

  /// Evalúa una expresión aritmética, porcentaje (`19% de 1200`) o ecuación lineal (`2x + 4 = 10`).
  MathEvaluationResult evaluate(String rawInput) {
    final input = rawInput.trim();
    if (input.isEmpty) {
      return const MathEvaluationResult(
        ok: false,
        input: '',
        formatted: 'Expresión vacía',
      );
    }

    final adv = const MathAdvancedSolver().trySolve(input);
    if (adv != null) return adv;

    final pctMatch = _percentOfRegex.firstMatch(input);
    if (pctMatch != null) {
      final pct = _parseNum(pctMatch.group(1)!);
      final base = _parseNum(pctMatch.group(2)!);
      if (pct != null && base != null) {
        final res = (pct / 100.0) * base;
        return MathEvaluationResult(
          ok: true,
          input: input,
          value: res,
          formatted: _fmt(res),
          detail: '$pct% de ${_fmt(base)} = ${_fmt(res)}',
        );
      }
    }

    final eqMatch = _linearEqRegex.firstMatch(input.replaceAll(',', '.'));
    if (eqMatch != null) {
      return _solveLinear(input, eqMatch);
    }

    try {
      final tokens = MathExpressionParser.tokenize(input.replaceAll(',', '.'));
      final parser = MathExpressionParser(tokens);
      final value = parser.parseExpression();
      if (!parser.atEnd || value.isNaN || value.isInfinite) {
        return MathEvaluationResult(
          ok: false,
          input: input,
          formatted: 'Expresión inválida o indefinida',
        );
      }
      return MathEvaluationResult(
        ok: true,
        input: input,
        value: value,
        formatted: _fmt(value),
        detail: '$input = ${_fmt(value)}',
      );
    } catch (e) {
      return MathEvaluationResult(
        ok: false,
        input: input,
        formatted: 'Error matemático: $e',
      );
    }
  }

  /// Audita coherencia aritmética básica en líneas con `subtotal`, `iva/impuesto`, `descuento` y `total`.
  List<String> auditDocumentNumbers(String text) {
    final findings = <String>[];
    double? subtotal, tax, discount, total;

    for (final rawLine in text.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      final lower = line.toLowerCase();
      final numVal = _extractLastNumber(line);
      if (numVal == null) continue;
      if (lower.contains('subtotal') && subtotal == null) {
        subtotal = numVal;
      } else if ((lower.contains('iva') || lower.contains('impuesto')) && tax == null) {
        tax = numVal;
      } else if (lower.contains('descuento') && discount == null) {
        discount = numVal;
      } else if (RegExp(r'\btotal\b').hasMatch(lower) &&
          !lower.contains('subtotal') &&
          total == null) {
        total = numVal;
      }
    }

    if (subtotal != null && total != null) {
      final expected = subtotal + (tax ?? 0) - (discount ?? 0);
      final diff = (total - expected).abs();
      if (diff <= 0.05) {
        findings.add(
          'Consistencia aritmética verificada: subtotal (${_fmt(subtotal)}) '
          '${tax != null ? '+ impuesto (${_fmt(tax)}) ' : ''}'
          '${discount != null ? '- descuento (${_fmt(discount)}) ' : ''}'
          '= ${_fmt(total)}.',
        );
      } else {
        findings.add(
          'Posible discrepancia aritmética: esperado ${_fmt(expected)} '
          'pero el documento indica total ${_fmt(total)} (diferencia ${_fmt(diff)}).',
        );
      }
    }
    return findings;
  }

  MathEvaluationResult _solveLinear(String input, RegExpMatch m) {
    final aRaw = (m.group(1) ?? '').trim();
    final a = aRaw.isEmpty
        ? 1.0
        : (aRaw == '-' ? -1.0 : double.tryParse(aRaw) ?? 0.0);
    final bRaw = (m.group(2) ?? '0').replaceAll(' ', '');
    final b = double.tryParse(bRaw) ?? 0.0;
    final c = double.tryParse(m.group(3)!) ?? 0.0;
    if (a == 0) {
      return MathEvaluationResult(
        ok: false,
        input: input,
        formatted: b == c ? 'Infinitas soluciones' : 'Sin solución (a = 0)',
      );
    }
    final x = (c - b) / a;
    return MathEvaluationResult(
      ok: true,
      input: input,
      value: x,
      formatted: 'x = ${_fmt(x)}',
      detail: 'Ecuación lineal resuelta: x = (${_fmt(c)} - ${_fmt(b)}) / ${_fmt(a)} = ${_fmt(x)}',
    );
  }

  static double? _extractLastNumber(String line) {
    final matches = _moneyValueRegex.allMatches(line).toList();
    if (matches.isEmpty) return null;
    return _parseNum(matches.last.group(1) ?? '');
  }

  static double? _parseNum(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return null;
    if (clean.contains(',') && clean.contains('.')) {
      return double.tryParse(clean.replaceAll('.', '').replaceAll(',', '.'));
    }
    return double.tryParse(clean.replaceAll(',', '.'));
  }

  static String _fmt(double v) => v == v.roundToDouble()
      ? v.toInt().toString()
      : v.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');
}
