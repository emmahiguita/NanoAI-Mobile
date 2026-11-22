import 'dart:math' as math;

/// Parser recursivo descendente para expresiones aritméticas y funciones matemáticas.
final class MathExpressionParser {
  MathExpressionParser(this.tokens);

  final List<String> tokens;
  int pos = 0;

  bool get atEnd => pos >= tokens.length;
  String? get peek => atEnd ? null : tokens[pos];

  static List<String> tokenize(String s) => RegExp(
    r'\d+(?:\.\d+)?|[a-zA-Z_]+|[+\-*/^%()]',
  ).allMatches(s).map((m) => m.group(0)!).toList();

  double parseExpression() {
    var left = parseTerm();
    while (peek == '+' || peek == '-') {
      final op = tokens[pos++];
      final right = parseTerm();
      left = op == '+' ? left + right : left - right;
    }
    return left;
  }

  double parseTerm() {
    var left = parsePower();
    while (peek == '*' || peek == '/' || peek == '%') {
      final op = tokens[pos++];
      final right = parsePower();
      if (op == '*') {
        left *= right;
      } else if (op == '/') {
        if (right == 0) throw StateError('División por cero');
        left /= right;
      } else {
        left %= right;
      }
    }
    return left;
  }

  double parsePower() {
    final base = parseUnary();
    if (peek == '^') {
      pos++;
      return math.pow(base, parsePower()).toDouble();
    }
    return base;
  }

  double parseUnary() {
    if (peek == '-') {
      pos++;
      return -parseUnary();
    }
    if (peek == '+') {
      pos++;
      return parseUnary();
    }
    return parsePrimary();
  }

  double parsePrimary() {
    final t = peek ?? (throw StateError('Fin inesperado'));
    if (t == '(') {
      pos++;
      final val = parseExpression();
      if (peek != ')') throw StateError('Falta ")"');
      pos++;
      return val;
    }
    final numVal = double.tryParse(t);
    if (numVal != null) {
      pos++;
      return numVal;
    }
    pos++;
    final lower = t.toLowerCase();
    if (lower == 'pi') return math.pi;
    if (lower == 'e') return math.e;
    if (peek == '(') {
      pos++;
      final arg = parseExpression();
      if (peek != ')') throw StateError('Falta ")" en $lower');
      pos++;
      return switch (lower) {
        'sqrt' => math.sqrt(arg),
        'abs' => arg.abs(),
        'round' => arg.roundToDouble(),
        'floor' => arg.floorToDouble(),
        'ceil' => arg.ceilToDouble(),
        'sin' => math.sin(arg),
        'cos' => math.cos(arg),
        'tan' => math.tan(arg),
        'ln' || 'log' => math.log(arg),
        _ => throw StateError('Función desconocida: $lower'),
      };
    }
    throw StateError('Token inesperado: $t');
  }
}
