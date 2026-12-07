import 'dart:convert';
import 'dart:io';
import 'agy_bridge_server.dart';
import 'cli_scripts_installer.dart';

part 'agy_session_account.part.dart';

/// Gestiona la configuración en español, Git y el ecosistema Multi-CLI
/// (Antigravity, Codex, Open Code, Aider) dentro del entorno Linux de Nano Mobile.
class AgySessionHelper {
  const AgySessionHelper._();

  static const String _spanishDirective = '''
# Instrucciones Globales de Idioma y Motor (Nano Mobile)
- Responde, razona, explica y presenta resultados SIEMPRE en español claro, natural y fácil de leer.
- Traduce resúmenes, pasos, confirmaciones y explicaciones técnicas al español.
- Si se solicita inferencia local, utiliza el endpoint local en http://127.0.0.1:8080/v1.
''';

  /// Resuelve el directorio HOME real del entorno Nano (Android, iOS o escritorio).
  static String resolveHomeDir(String baseDir) {
    if (baseDir.isNotEmpty) return '$baseDir/home';
    if (Platform.isIOS) {
      final iosHome = Platform.environment['HOME'] ?? Directory.systemTemp.path;
      return '$iosHome/Library/Application Support/nano/home';
    }
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      final desktopHome =
          Platform.environment['USERPROFILE'] ??
          Platform.environment['HOME'] ??
          Directory.systemTemp.path;
      return '$desktopHome/.nano/home';
    }
    return '/data/user/0/dev.nanoai.mobile/files/nano/home';
  }

  /// Garantiza que el entorno tenga configurado el idioma español, Git
  /// preconfigurado y los alias y wrappers para Antigravity y Multi-CLI.
  static void ensureSpanishConfig(String baseDir) {
    final home = resolveHomeDir(baseDir);
    try {
      final geminiDir = Directory('$home/.gemini');
      if (!geminiDir.existsSync()) {
        geminiDir.createSync(recursive: true);
      }
      final geminiMd = File('${geminiDir.path}/GEMINI.md');
      if (!geminiMd.existsSync() ||
          !geminiMd.readAsStringSync().contains('Instrucciones Globales')) {
        geminiMd.writeAsStringSync(_spanishDirective);
      }
      final agentsMd = File('$home/AGENTS.md');
      if (!agentsMd.existsSync()) {
        agentsMd.writeAsStringSync(_spanishDirective);
      }

      // Preconfiguración universal de Git para evitar bloqueos
      final gitConfig = File('$home/.gitconfig');
      if (!gitConfig.existsSync()) {
        gitConfig.writeAsStringSync(
          '[user]\n\tname = Nano Developer\n\temail = dev@nanoai.mobile\n'
          '[init]\n\tdefaultBranch = main\n'
          '[core]\n\tautocrlf = input\n',
        );
      }

      // Asegurar ejecutables de Codex y Open Code en $HOME/bin/
      CliScriptsInstaller.ensureScripts(home);
      if (Platform.isWindows) return;

      // Inyección de Aliases en .bashrc para Antigravity, Multi-CLI y Git (POSIX)
      final bashrc = File('$home/.bashrc');
      final base = Directory(home).parent.path;
      final shBin = Platform.isIOS ? '/bin/sh' : '/system/bin/sh';
      final agyExec = '$shBin "$base/agy"';
      final bridgeEnv = '$home/.gemini/antigravity-cli/bridge.env';
      final aliasLines = "export PATH=\"\$HOME/bin:$base/bin:$base:\$PATH\"\n"
          "[ -f \"$bridgeEnv\" ] && . \"$bridgeEnv\"\n"
          "alias agy='$agyExec'\n"
          "alias antigravity='$agyExec'\n"
          "alias agy-local='OPENAI_BASE_URL=http://127.0.0.1:8080/v1 OPENAI_API_KEY=nano $agyExec'\n"
          "alias codex-local='OPENAI_BASE_URL=http://127.0.0.1:8080/v1 OPENAI_API_KEY=nano codex'\n"
          "alias opencode-local='OPENAI_BASE_URL=http://127.0.0.1:8080/v1 OPENAI_API_KEY=nano opencode'\n"
          "alias aider-local='OPENAI_BASE_URL=http://127.0.0.1:8080/v1 OPENAI_API_KEY=nano aider --model openai/nano-local'\n"
          "alias gs='git status'\n"
          "alias gl='git log --oneline -n 10'\n"
          "alias gd='git diff'\n"
          "alias ga='git add'\n"
          "alias gc='git commit -m'\n"
          "alias gco='git checkout'\n"
          "alias gp='git push'\n"
          "alias gpl='git pull'\n";

      if (!bashrc.existsSync()) {
        bashrc.writeAsStringSync(aliasLines);
      } else {
        final content = bashrc.readAsStringSync();
        if (!content.contains("alias agy='$agyExec'")) {
          final cleaned = content
              .replaceAll("alias agy='/usr/bin/agy 2>/dev/null'\n", '')
              .replaceAll("alias antigravity='/usr/bin/agy 2>/dev/null'\n", '')
              .replaceAll(
                "alias agy-local='OPENAI_BASE_URL=http://127.0.0.1:8080/v1 OPENAI_API_KEY=nano /usr/bin/agy 2>/dev/null'\n",
                '',
              )
              .replaceAll("alias agy='/system/bin/sh \"\$HOME/bin/agy\"'\n", '')
              .replaceAll(
                "alias antigravity='/system/bin/sh \"\$HOME/bin/agy\"'\n",
                '',
              )
              .replaceAll(
                "alias agy-local='OPENAI_BASE_URL=http://127.0.0.1:8080/v1 OPENAI_API_KEY=nano /system/bin/sh \"\$HOME/bin/agy\"'\n",
                '',
              );
          bashrc.writeAsStringSync('$cleaned\n$aliasLines');
        }
      }
    } catch (_) {}
  }

  /// Escribe el token efímero del bridge en `$HOME/.gemini/antigravity-cli/bridge.env`.
  static void writeBridgeTokenEnv(String baseDir, String? token) =>
      _AgySessionAccountSync.writeBridgeTokenEnv(baseDir, token);

  /// Sincroniza la cuenta de Google autenticada en Nano con el bridge y el token OAuth local del CLI.
  static void syncGoogleAccountSession({
    String baseDir = '',
    required String? email,
    String? displayName,
  }) => _AgySessionAccountSync.syncGoogleAccountSession(
    baseDir: baseDir,
    email: email,
    displayName: displayName,
  );

  /// Lee el correo de Google persistido en la sesión local del CLI si existe.
  static String? readActiveAccountEmail(String baseDir) =>
      _AgySessionAccountSync.readActiveAccountEmail(baseDir);

  /// Comprueba si existe una sesión OAuth activa de Antigravity CLI guardada.
  static bool hasActiveSession(String baseDir) =>
      _AgySessionAccountSync.hasActiveSession(baseDir);

  /// Cierra la sesión actual de Antigravity CLI eliminando los tokens OAuth locales.
  static bool logoutAndClearSession(String baseDir) =>
      _AgySessionAccountSync.logoutAndClearSession(baseDir);
}
