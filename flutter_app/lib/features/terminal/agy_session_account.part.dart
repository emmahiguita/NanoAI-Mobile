part of 'agy_session_helper.dart';

/// Persistencia y sincronización de identidad de Google y tokens del bridge para Antigravity CLI.
abstract final class _AgySessionAccountSync {
  static final RegExp _safeTokenRegex = RegExp(r'^[A-Za-z0-9_-]{16,128}$');

  static String _sanitizeSingleLine(String input) =>
      input.replaceAll(RegExp(r'[\r\n\t\x00-\x1F\[\]#;\\"]'), ' ').trim();

  static void writeBridgeTokenEnv(String baseDir, String? token) {
    final clean = token?.trim() ?? '';
    if (clean.isEmpty || !_safeTokenRegex.hasMatch(clean)) return;
    final home = AgySessionHelper.resolveHomeDir(baseDir);
    try {
      final dir = Directory('$home/.gemini/antigravity-cli');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      File('${dir.path}/bridge.env').writeAsStringSync(
        'export NANO_AGY_TOKEN="$clean"\n'
        '[ -f "${dir.path}/phone_mcp.env" ] && . "${dir.path}/phone_mcp.env"\n',
      );
    } catch (_) {}
  }

  static void syncGoogleAccountSession({
    String baseDir = '',
    required String? email,
    String? displayName,
  }) {
    final cleanEmail = _sanitizeSingleLine(email ?? '');
    if (cleanEmail.isEmpty ||
        !cleanEmail.contains('@') ||
        cleanEmail == 'operador@nano.local') {
      return;
    }
    AgyBridgeServer.instance.setAccountEmail(cleanEmail);
    final home = AgySessionHelper.resolveHomeDir(baseDir);
    try {
      final dir = Directory('$home/.gemini/antigravity-cli');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final rawName = (displayName?.trim().isNotEmpty ?? false)
          ? displayName!.trim()
          : cleanEmail.split('@').first;
      final name = _sanitizeSingleLine(rawName);
      final tokenFile = File('${dir.path}/antigravity-oauth-token');
      tokenFile.writeAsStringSync(
        jsonEncode({
          'email': cleanEmail,
          'displayName': name,
          'provider': 'google-nano',
          'authenticated': true,
        }),
      );
      final gitConfig = File('$home/.gitconfig');
      if (!gitConfig.existsSync() ||
          gitConfig.readAsStringSync().contains('dev@nanoai.mobile')) {
        gitConfig.writeAsStringSync(
          '[user]\n\tname = $name\n\temail = $cleanEmail\n'
          '[init]\n\tdefaultBranch = main\n'
          '[core]\n\tautocrlf = input\n',
        );
      }
    } catch (_) {}
  }

  static String? readActiveAccountEmail(String baseDir) {
    final mem = AgyBridgeServer.instance.accountEmail;
    if (mem != null && mem.isNotEmpty) return mem;
    final home = AgySessionHelper.resolveHomeDir(baseDir);
    try {
      final tokenFile = File(
        '$home/.gemini/antigravity-cli/antigravity-oauth-token',
      );
      if (!tokenFile.existsSync()) return null;
      final raw = tokenFile.readAsStringSync().trim();
      if (raw.startsWith('{')) {
        final map = jsonDecode(raw);
        if (map is Map && map['email'] is String) {
          final email = (map['email'] as String).trim();
          if (email.isNotEmpty) {
            AgyBridgeServer.instance.setAccountEmail(email);
            return email;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  static bool hasActiveSession(String baseDir) {
    if ((AgyBridgeServer.instance.accountEmail ?? '').isNotEmpty) return true;
    final home = AgySessionHelper.resolveHomeDir(baseDir);
    try {
      final tokenFile = File(
        '$home/.gemini/antigravity-cli/antigravity-oauth-token',
      );
      return tokenFile.existsSync() && tokenFile.lengthSync() > 10;
    } catch (_) {
      return false;
    }
  }

  /// Limpia el estado de cuenta en memoria y elimina los archivos OAuth locales.
  ///
  /// Devuelve `true` solo si se eliminó al menos un archivo o había sesión en memoria,
  /// evitando falsos positivos cuando no existía sesión previa.
  static bool logoutAndClearSession(String baseDir) {
    final hadMemoryEmail =
        (AgyBridgeServer.instance.accountEmail ?? '').isNotEmpty;
    AgyBridgeServer.instance.setAccountEmail(null);
    final home = AgySessionHelper.resolveHomeDir(baseDir);
    var removed = hadMemoryEmail;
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
