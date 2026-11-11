import 'dart:io';

/// Gestiona la configuración en español y el ciclo de vida de sesión/cuentas
/// de Antigravity CLI (`agy`) dentro del entorno Linux local de Nano Mobile.
class AgySessionHelper {
  const AgySessionHelper._();

  static const String _spanishDirective = '''
# Instrucciones Globales de Idioma (Nano Mobile)
- Responde, razona, explica y presenta resultados SIEMPRE en español claro, natural y fácil de leer.
- Traduce resúmenes, pasos, confirmaciones y explicaciones técnicas al español.
''';

  /// Resuelve el directorio HOME real del entorno Nano (`/files/nano/home`).
  static String resolveHomeDir(String baseDir) {
    if (baseDir.isNotEmpty) return '$baseDir/home';
    return '/data/user/0/dev.nanoai.mobile/files/nano/home';
  }

  /// Garantiza que Antigravity CLI tenga configurado el idioma español por
  /// defecto (`GEMINI.md` y `AGENTS.md`) y alias limpios sin ruido de stderr.
  static void ensureSpanishConfig(String baseDir) {
    final home = resolveHomeDir(baseDir);
    try {
      final geminiDir = Directory('$home/.gemini');
      if (!geminiDir.existsSync()) {
        geminiDir.createSync(recursive: true);
      }
      final geminiMd = File('${geminiDir.path}/GEMINI.md');
      if (!geminiMd.existsSync() ||
          !geminiMd.readAsStringSync().contains('Instrucciones Globales de Idioma')) {
        geminiMd.writeAsStringSync(_spanishDirective);
      }
      final agentsMd = File('$home/AGENTS.md');
      if (!agentsMd.existsSync()) {
        agentsMd.writeAsStringSync(_spanishDirective);
      }
      final bashrc = File('$home/.bashrc');
      const aliasLine = "alias agy='/usr/bin/agy 2>/dev/null'\n"
          "alias antigravity='/usr/bin/agy 2>/dev/null'\n";
      if (!bashrc.existsSync()) {
        bashrc.writeAsStringSync(aliasLine);
      } else {
        final content = bashrc.readAsStringSync();
        if (!content.contains("alias agy=")) {
          bashrc.writeAsStringSync('$content\n$aliasLine');
        }
      }
    } catch (_) {}
  }

  /// Comprueba si existe una sesión OAuth activa de Antigravity CLI guardada.
  static bool hasActiveSession(String baseDir) {
    final home = resolveHomeDir(baseDir);
    try {
      final tokenFile = File(
        '$home/.gemini/antigravity-cli/antigravity-oauth-token',
      );
      return tokenFile.existsSync() && tokenFile.lengthSync() > 10;
    } catch (_) {
      return false;
    }
  }

  /// Cierra la sesión actual de Antigravity CLI eliminando los tokens OAuth
  /// locales para permitir iniciar sesión limpiamente con otra cuenta de Google.
  static bool logoutAndClearSession(String baseDir) {
    final home = resolveHomeDir(baseDir);
    var removed = false;
    final paths = <String>[
      '$home/.gemini/antigravity-cli/antigravity-oauth-token',
      '$home/.config/antigravity/plugin-secrets.json',
    ];
    for (final path in paths) {
      try {
        final f = File(path);
        if (f.existsSync()) {
          f.deleteSync();
          removed = true;
        }
      } catch (_) {}
    }
    return removed;
  }
}
