/// Interpreta palabras literales para Terminal y Automatización. Las
/// expansiones y operadores se ejecutan en el shell del entorno.
abstract final class LinuxCommandLine {
  /// Conserva argumentos vacíos, espacios citados y escapes de shell.
  static List<String> words(String command) {
    final words = <String>[];
    final word = StringBuffer();
    String? quote;
    var started = false;
    for (var index = 0; index < command.length; index++) {
      final char = command[index];
      if (char == r'\' && quote != "'") {
        if (index + 1 == command.length) {
          throw const FormatException('Escape de shell sin cerrar.');
        }
        final next = command[index + 1];
        if (quote == null ||
            r'"\$'
                    '`\n'
                .contains(next)) {
          index++;
          if (next != '\n') word.write(next);
          started = started || next != '\n';
          continue;
        }
      }
      if (char == quote || (quote == null && (char == '"' || char == "'"))) {
        quote = char == quote ? null : char;
        started = true;
      } else if (quote == null && _space(char)) {
        if (started) words.add(word.toString());
        word.clear();
        started = false;
      } else {
        word.write(char);
        started = true;
      }
    }
    if (quote != null) {
      throw const FormatException('Comillas sin cerrar.');
    }
    if (started) words.add(word.toString());
    return words;
  }

  /// Decide si una línea libre necesita interpretar sintaxis en Bash.
  static bool requiresShell(String command) {
    String? quote;
    var wordStart = true;
    for (var index = 0; index < command.length; index++) {
      final char = command[index];
      if (char == r'\' && quote != "'" && index + 1 < command.length) {
        index++;
        wordStart = false;
        continue;
      }
      if (char == quote || (quote == null && (char == '"' || char == "'"))) {
        quote = char == quote ? null : char;
        wordStart = false;
        continue;
      }
      if (quote != "'" && (char == r'$' || char == '`')) return true;
      if (quote != null) continue;
      if ('|&;<>\n()*?['.contains(char) ||
          (wordStart && (char == '~' || char == '#'))) {
        return true;
      }
      wordStart = _space(char);
    }
    final first = words(command).firstOrNull ?? '';
    return RegExp(r'^[A-Za-z_][A-Za-z0-9_]*=').hasMatch(first) ||
        const {
          'export',
          'source',
          '.',
          'set',
          'unset',
          'trap',
          'exec',
        }.contains(first);
  }

  static bool _space(String char) =>
      char == ' ' || char == '\t' || char == '\n';
}
