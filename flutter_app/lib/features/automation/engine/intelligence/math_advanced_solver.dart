import 'dart:math' as math;

import 'math_expression_evaluator.dart';
import 'math_symbolic_engine.dart';

/// Resolvedor matemático avanzado: ecuaciones cuadráticas (`ax^2+bx+c=0`),
/// sistemas lineales 2x2 (`a1x+b1y=c1; a2x+b2y=c2`) y estadística vectorial `stats(...)`.
final class MathAdvancedSolver {
  const MathAdvancedSolver();

  static final _statsRegex = RegExp(
    r'^\s*stats\s*\(([^)]+)\)\s*$',
    caseSensitive: false,
  );
  static final _quadRegex = RegExp(
    r'^\s*(-?\d*(?:\.\d+)?)?\s*x\^2\s*([+-]\s*\d*(?:\.\d+)?)?\s*x?\s*([+-]\s*\d+(?:\.\d+)?)?\s*=\s*(-?\d+(?:\.\d+)?)\s*$',
    caseSensitive: false,
  );

  /// Intenta resolver `diff(...)`, `integrate(...)`, `solve2x2(...)`, `stats(...)` o cuadráticas.
  MathEvaluationResult? trySolve(String rawInput) {
    final symbolic = const MathSymbolicEngine().trySolve(rawInput);
    if (symbolic != null) return symbolic;

    final normalized = rawInput.trim().replaceAll(',', '.');
    final statsMatch = _statsRegex.firstMatch(rawInput.trim());
    if (statsMatch != null) return _solveStats(rawInput, statsMatch.group(1)!);

    if (normalized.contains('x^2')) {
      final qMatch = _quadRegex.firstMatch(normalized.replaceAll(' ', ''));
      if (qMatch != null) return _solveQuadratic(rawInput, qMatch);
    }
    return null;
  }

  MathEvaluationResult _solveStats(String input, String body) {
    final nums = body
        .split(RegExp(r'[,;\s]+'))
        .map((s) => double.tryParse(s.trim()))
        .whereType<double>()
        .toList();
    if (nums.isEmpty) {
      return MathEvaluationResult(
        ok: false,
        input: input,
        formatted: 'stats() requiere al menos un número.',
      );
    }
    final sorted = [...nums]..sort();
    final sum = nums.fold<double>(0, (a, b) => a + b);
    final mean = sum / nums.length;
    final mid = nums.length ~/ 2;
    final median = nums.length.isOdd
        ? sorted[mid]
        : (sorted[mid - 1] + sorted[mid]) / 2.0;
    final variance = nums.length > 1
        ? nums.fold<double>(0, (acc, v) => acc + math.pow(v - mean, 2)) /
            (nums.length - 1)
        : 0.0;
    final stddev = math.sqrt(variance);
    return MathEvaluationResult(
      ok: true,
      input: input,
      value: mean,
      formatted: 'media=${_f(mean)}, mediana=${_f(median)}, suma=${_f(sum)}',
      detail: 'n=${nums.length}, suma=${_f(sum)}, media=${_f(mean)}, '
          'mediana=${_f(median)}, min=${_f(sorted.first)}, max=${_f(sorted.last)}, '
          'stddev=${_f(stddev)}',
    );
  }

  MathEvaluationResult _solveQuadratic(String input, RegExpMatch m) {
    final a = _coef(m.group(1), defaultOne: true);
    final b = _coef(m.group(2), defaultOne: m.group(0)!.contains('x') && !m.group(0)!.endsWith('x^2'));
    final cLeft = _coef(m.group(3), defaultOne: false);
    final cRight = double.tryParse(m.group(4)!) ?? 0.0;
    final c = cLeft - cRight;
    if (a == 0) {
      return MathEvaluationResult(
        ok: false,
        input: input,
        formatted: 'Coeficiente cuadrático a = 0.',
      );
    }
    final disc = b * b - 4 * a * c;
    if (disc < 0) {
      final real = -b / (2 * a);
      final imag = math.sqrt(-disc) / (2 * a);
      return MathEvaluationResult(
        ok: true,
        input: input,
        formatted: 'x1=${_f(real)}+${_f(imag)}i, x2=${_f(real)}-${_f(imag)}i',
        detail: 'Discriminante=${_f(disc)} < 0 (raíces complejas).',
      );
    }
    final sqrtD = math.sqrt(disc);
    final x1 = (-b + sqrtD) / (2 * a);
    final x2 = (-b - sqrtD) / (2 * a);
    return MathEvaluationResult(
      ok: true,
      input: input,
      value: x1,
      formatted: disc == 0 ? 'x=${_f(x1)}' : 'x1=${_f(x1)}, x2=${_f(x2)}',
      detail: 'Ecuación cuadrática (${_f(a)}x^2 + ${_f(b)}x + ${_f(c)} = 0): '
          'x1=${_f(x1)}, x2=${_f(x2)}',
    );
  }

  static double _coef(String? raw, {required bool defaultOne}) {
    final s = (raw ?? '').trim();
    if (s.isEmpty) return defaultOne ? 1.0 : 0.0;
    if (s == '+') return 1.0;
    if (s == '-') return -1.0;
    return double.tryParse(s) ?? 0.0;
  }

  static String _f(double v) => v == v.roundToDouble()
      ? v.toInt().toString()
      : v.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');
}
