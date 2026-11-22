/// Parser proposicional booleano (`AND`, `OR`, `NOT`, `IMPLIES`, `XOR`, `IFF`).
final class LogicFormulaParser {
  LogicFormulaParser(this.tokens, this.env);

  final List<String> tokens;
  final Map<String, bool> env;
  int pos = 0;

  static const keywords = {
    'AND',
    'OR',
    'NOT',
    'IMPLIES',
    'XOR',
    'IFF',
    'Y',
    'O',
    'NO',
  };

  static List<String> tokenize(String input) {
    final normalized = input
        .replaceAll('<->', ' IFF ')
        .replaceAll('->', ' IMPLIES ')
        .replaceAll('=>', ' IMPLIES ')
        .replaceAll('&&', ' AND ')
        .replaceAll('||', ' OR ')
        .replaceAll('!', ' NOT ');
    return RegExp(r'[A-Za-z_][A-Za-z0-9_]*|[()]')
        .allMatches(normalized)
        .map((m) => m.group(0)!)
        .toList();
  }

  String? get peek => pos < tokens.length ? tokens[pos] : null;
  String? get peekUpper => peek?.toUpperCase();

  bool parseIff() {
    var left = parseImplies();
    while (peekUpper == 'IFF') {
      pos++;
      left = left == parseImplies();
    }
    return left;
  }

  bool parseImplies() {
    final left = parseOr();
    if (peekUpper == 'IMPLIES') {
      pos++;
      return !left || parseImplies();
    }
    return left;
  }

  bool parseOr() {
    var left = parseAnd();
    while (peekUpper == 'OR' || peekUpper == 'O' || peekUpper == 'XOR') {
      final op = tokens[pos++].toUpperCase();
      final right = parseAnd();
      left = op == 'XOR' ? (left != right) : (left || right);
    }
    return left;
  }

  bool parseAnd() {
    var left = parseUnary();
    while (peekUpper == 'AND' || peekUpper == 'Y') {
      pos++;
      left = left && parseUnary();
    }
    return left;
  }

  bool parseUnary() {
    if (peekUpper == 'NOT' || peekUpper == 'NO') {
      pos++;
      return !parseUnary();
    }
    final t = peek ?? (throw StateError('Fin inesperado en fórmula lógica'));
    if (t == '(') {
      pos++;
      final val = parseIff();
      if (peek != ')') throw StateError('Falta ")"');
      pos++;
      return val;
    }
    pos++;
    final upper = t.toUpperCase();
    if (upper == 'TRUE' || upper == 'V') return true;
    if (upper == 'FALSE' || upper == 'F') return false;
    return env[t] ?? false;
  }
}
