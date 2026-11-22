import 'math_expression_evaluator.dart';
import 'math_expression_parser.dart';

/// Motor simbólico/numérico avanzado: derivadas polinómicas (`diff(...)`),
/// integración definida por Simpson (`integrate(expr, a, b)`) y sistemas 2x2 (`solve2x2(...)`).
final class MathSymbolicEngine {
  const MathSymbolicEngine();

  static final _diffRegex = RegExp(r'^\s*diff\s*\(([^)]+)\)\s*$', caseSensitive: false);
  static final _intRegex = RegExp(
    r'^\s*integrate\s*\(([^,]+),([^,]+),([^)]+)\)\s*$',
    caseSensitive: false,
  );
  static final _sys2x2Regex = RegExp(
    r'^\s*solve2x2\s*\(([^)]+)\)\s*$',
    caseSensitive: false,
  );

  MathEvaluationResult? trySolve(String rawInput) {
    final input = rawInput.trim();
    final dMatch = _diffRegex.firstMatch(input);
    if (dMatch != null) return _differentiatePoly(input, dMatch.group(1)!);

    final iMatch = _intRegex.firstMatch(input);
    if (iMatch != null) {
      return _integrateSimpson(input, iMatch.group(1)!, iMatch.group(2)!, iMatch.group(3)!);
    }

    final sMatch = _sys2x2Regex.firstMatch(input);
    if (sMatch != null) return _solve2x2(input, sMatch.group(1)!);
    return null;
  }

  MathEvaluationResult _differentiatePoly(String input, String expr) {
    final clean = expr.replaceAll(' ', '').replaceAll('-', '+-');
    final rawTerms = clean.split('+').where((t) => t.isNotEmpty);
    final outTerms = <String>[];

    for (final term in rawTerms) {
      if (!term.contains('x')) continue;
      final parts = term.split('x');
      final coefStr = parts[0];
      final coef = coefStr.isEmpty
          ? 1.0
          : (coefStr == '-' ? -1.0 : double.tryParse(coefStr) ?? 0.0);
      var exp = 1;
      if (parts.length > 1 && parts[1].startsWith('^')) {
        exp = int.tryParse(parts[1].substring(1)) ?? 1;
      }
      if (exp == 0 || coef == 0) continue;
      final newCoef = coef * exp;
      final newExp = exp - 1;
      final cFmt = _f(newCoef);
      if (newExp == 0) {
        outTerms.add(cFmt);
      } else if (newExp == 1) {
        outTerms.add('${cFmt}x');
      } else {
        outTerms.add('${cFmt}x^$newExp');
      }
    }
    final derivative = outTerms.isEmpty ? '0' : outTerms.join(' + ').replaceAll('+ -', '- ');
    return MathEvaluationResult(
      ok: true,
      input: input,
      formatted: "f'(x) = $derivative",
      detail: "Derivada simbólica de $expr respecto a x: $derivative",
    );
  }

  MathEvaluationResult _integrateSimpson(String input, String expr, String aStr, String bStr) {
    final a = double.tryParse(aStr.trim());
    final b = double.tryParse(bStr.trim());
    if (a == null || b == null) {
      return MathEvaluationResult(ok: false, input: input, formatted: 'Límites inválidos.');
    }
    const n = 100;
    final h = (b - a) / n;
    double evalAt(double x) {
      final replaced = expr.replaceAll(RegExp(r'\bx\b', caseSensitive: false), '(${x.toStringAsFixed(8)})');
      final tokens = MathExpressionParser.tokenize(replaced.replaceAll(',', '.'));
      return MathExpressionParser(tokens).parseExpression();
    }

    try {
      var sum = evalAt(a) + evalAt(b);
      for (var i = 1; i < n; i++) {
        final x = a + i * h;
        sum += (i.isOdd ? 4.0 : 2.0) * evalAt(x);
      }
      final result = (h / 3.0) * sum;
      return MathEvaluationResult(
        ok: true,
        input: input,
        value: result,
        formatted: _f(result),
        detail: 'Integral definida de $expr en [${_f(a)}, ${_f(b)}] ≈ ${_f(result)}',
      );
    } catch (e) {
      return MathEvaluationResult(ok: false, input: input, formatted: 'Error integrando: $e');
    }
  }

  MathEvaluationResult _solve2x2(String input, String body) {
    final nums = body
        .split(RegExp(r'[,;\s]+'))
        .map((s) => double.tryParse(s.trim()))
        .whereType<double>()
        .toList();
    if (nums.length != 6) {
      return MathEvaluationResult(
        ok: false,
        input: input,
        formatted: 'solve2x2 requiere 6 coeficientes: (a1,b1,c1; a2,b2,c2).',
      );
    }
    final a1 = nums[0], b1 = nums[1], c1 = nums[2];
    final a2 = nums[3], b2 = nums[4], c2 = nums[5];
    final det = a1 * b2 - a2 * b1;
    if (det.abs() < 1e-12) {
      return MathEvaluationResult(
        ok: false,
        input: input,
        formatted: 'Sistema sin solución única (determinante = 0).',
      );
    }
    final x = (c1 * b2 - c2 * b1) / det;
    final y = (a1 * c2 - a2 * c1) / det;
    return MathEvaluationResult(
      ok: true,
      input: input,
      formatted: 'x=${_f(x)}, y=${_f(y)}',
      detail: 'Sistema 2x2 resuelto (det=${_f(det)}): x=${_f(x)}, y=${_f(y)}',
    );
  }

  static String _f(double v) => v == v.roundToDouble()
      ? v.toInt().toString()
      : v.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');
}
