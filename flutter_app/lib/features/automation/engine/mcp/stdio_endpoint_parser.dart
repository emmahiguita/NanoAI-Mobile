// stdio_endpoint_parser.dart — Tokeniza endpoints `stdio://` sin usar shell.
//
// QUÉ HACE: Convierte `stdio://"C:\Program Files\x\python.exe" "D:\mi dir\mcp.py"`
// en una lista de argumentos exacta para `Process.start`.
// CÓMO FUNCIONA: Tokenizador con comillas dobles y espacios; después valida
// caracteres peligrosos y bloquea shells.
// POR QUÉ EXISTE: Las rutas de Windows con espacios eran imposibles de registrar
// como servidor MCP; lanzar con `runInShell` sería una inyección de comandos.

abstract final class StdioEndpointParser {
  static const String prefix = 'stdio://';

  /// Caracteres que nunca deben llegar como parte de un argumento.
  static final RegExp _unsafeChars = RegExp(r'[;&|`$<>\r\n]');
  static final RegExp _whitespace = RegExp(r'\s');

  /// Intérpretes de shell: permitirían ejecutar texto arbitrario.
  static const Set<String> blockedExecutables = {
    'rm', 'rmdir', 'dd', 'mkfs', 'chmod', 'chown', 'kill', 'pkill',
    'sh', 'bash', 'ash', 'zsh', 'cmd', 'cmd.exe', 'powershell',
    'powershell.exe', 'pwsh', 'pwsh.exe', 'wsl', 'wsl.exe',
  };

  /// Devuelve ejecutable + argumentos o lanza [FormatException].
  static List<String> parse(String? rawEndpoint) {
    final raw = (rawEndpoint ?? '').trim();
    if (!raw.startsWith(prefix)) {
      throw const FormatException('stdio_endpoint_must_start_with_stdio');
    }
    final command = raw.substring(prefix.length).trim();
    if (command.isEmpty) throw const FormatException('empty_stdio_command');
    final tokens = _tokenize(command);
    if (tokens.isEmpty) throw const FormatException('empty_stdio_command');
    for (final token in tokens) {
      if (_unsafeChars.hasMatch(token)) {
        throw const FormatException('unsafe_stdio_argument');
      }
    }
    final executable = _baseName(tokens.first).toLowerCase();
    if (executable.isEmpty || blockedExecutables.contains(executable)) {
      throw const FormatException('blocked_stdio_executable');
    }
    return tokens;
  }

  /// Respeta comillas dobles y colapsa espacios fuera de ellas.
  static List<String> _tokenize(String command) {
    final tokens = <String>[];
    final buffer = StringBuffer();
    var quoted = false;
    var hasContent = false;

    void flush() {
      if (!hasContent) return;
      tokens.add(buffer.toString());
      buffer.clear();
      hasContent = false;
    }

    for (final rune in command.runes) {
      final char = String.fromCharCode(rune);
      if (char == '"') {
        quoted = !quoted;
        hasContent = true;
        continue;
      }
      if (!quoted && _whitespace.hasMatch(char)) {
        flush();
        continue;
      }
      buffer.write(char);
      hasContent = true;
    }
    if (quoted) throw const FormatException('unterminated_stdio_quote');
    flush();
    return tokens;
  }

  /// Nombre del ejecutable sin ruta, tolerando separadores Windows y POSIX.
  static String _baseName(String path) {
    final parts = path.split(RegExp(r'[\\/]')).where((p) => p.isNotEmpty);
    return parts.isEmpty ? '' : parts.last;
  }
}
