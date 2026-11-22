part of 'terminal_core.dart';

/// Comparte la interpretación de argumentos con el ejecutor de Automatización.
mixin _TerminalParsing on _TerminalStateBase {
  /// Conserva las palabras de las rutas locales y los alias de Terminal.
  @override
  List<String> _tok(String command) => LinuxCommandLine.words(command);

  /// Delega al shell las expansiones y deja los argumentos citados literales.
  @override
  bool _hasShellOps(String command) {
    try {
      return LinuxCommandLine.requiresShell(command);
    } on FormatException {
      // El shell devuelve su diagnóstico habitual de sintaxis.
      return true;
    }
  }
}
