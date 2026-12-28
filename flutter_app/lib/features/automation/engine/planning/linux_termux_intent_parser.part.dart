part of 'linux_voice_command_parser.dart';

/// Intérprete determinista de comandos directos (`!cmd`, `$ cmd`) e intenciones
/// humanas en español orientadas a Termux/Linux sin gastar tokens del LLM.
///
/// QUÉ HACE:
/// Convierte entradas como `!ls -la`, `instala python en termux`, `actualiza paquetes en termux`,
/// `espacio en termux`, `memoria en termux` o `procesos en termux` en un `ToolCall('linux.run')`.
///
/// CÓMO FUNCIONA:
/// - Prefijo `!` o `$ ` (exigiendo inicio alfabético/ruta en `$` para no capturar dinero `$100`):
///   despacha el comando exacto al ejecutor gobernado `linux.run`.
/// - Peticiones de paquetes en español: exige contexto explícito de Termux/terminal/linux y
///   valida nombres de paquete seguros (`^[a-zA-Z0-9._+-]+$`) antes de construir `pkg`.
///
/// POR QUÉ EXISTE:
/// Permite operar Termux directamente desde Chat con confirmación humana previa y archivo `< 199` líneas.
abstract final class _TermuxNaturalIntentParser {
  static final _bangCmdRe = RegExp(r'^!\s*([^\s!].*)$');
  static final _dollarCmdRe = RegExp(r'^\$\s+([a-zA-Z_./~].*)$');
  static final _pkgNameRe = RegExp(r'^[a-zA-Z0-9._+-]+$');

  static final _updateRe = RegExp(
    r'^(?:actualiza|actualizar)\s+(?:los\s+)?paquetes(?:\s+(?:en|de)\s+(?:termux|linux|terminal|consola))?$',
    caseSensitive: false,
  );
  static final _installRe = RegExp(
    r'^(?:instala|instalar)\s+(.+?)\s+(?:en|con)\s+(?:termux|linux|terminal|consola)$',
    caseSensitive: false,
  );
  static final _uninstallRe = RegExp(
    r'^(?:desinstala|desinstalar|elimina|eliminar|quita|quitar)\s+(?:el\s+paquete\s+)?(.+?)\s+(?:en|de)\s+(?:termux|linux|terminal|consola)$',
    caseSensitive: false,
  );
  static final _searchPkgRe = RegExp(
    r'^(?:busca|buscar)\s+(?:el\s+paquete\s+|paquetes?\s+)?(.+?)\s+en\s+(?:termux|terminal)$',
    caseSensitive: false,
  );
  static final _diskRe = RegExp(
    r'\b(?:espacio|almacenamiento|disco)\b.*\b(?:termux|linux|terminal|consola)\b',
    caseSensitive: false,
  );
  static final _memRe = RegExp(
    r'\b(?:memoria|ram)\b.*\b(?:termux|linux|terminal|consola)\b',
    caseSensitive: false,
  );
  static final _procRe = RegExp(
    r'\b(?:procesos)\b.*\b(?:termux|linux|terminal|consola)\b',
    caseSensitive: false,
  );

  static ParsedLinuxCommand? parse(String g) {
    final bang = _bangCmdRe.firstMatch(g) ?? _dollarCmdRe.firstMatch(g);
    if (bang != null) {
      final cmd = bang.group(1)!.trim();
      if (cmd.isNotEmpty) return _run(cmd);
    }
    if (_updateRe.hasMatch(g)) return _run('pkg update -y && pkg upgrade -y');
    final inst = _installRe.firstMatch(g);
    if (inst != null) {
      final pkgs = _safePackages(inst.group(1)!);
      if (pkgs != null) return _run('pkg install -y $pkgs');
    }
    final uninst = _uninstallRe.firstMatch(g);
    if (uninst != null) {
      final pkgs = _safePackages(uninst.group(1)!);
      if (pkgs != null) return _run('pkg uninstall -y $pkgs');
    }
    final search = _searchPkgRe.firstMatch(g);
    if (search != null) {
      final q = _safePackages(search.group(1)!);
      if (q != null) return _run('pkg search $q');
    }
    if (_diskRe.hasMatch(g)) return _run('df -h');
    if (_memRe.hasMatch(g)) return _run('free -h');
    if (_procRe.hasMatch(g)) return _run('ps -ef');
    return null;
  }

  static String? _safePackages(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'\by\b', caseSensitive: false), ' ')
        .replaceAll(',', ' ')
        .trim();
    if (cleaned.isEmpty) return null;
    final parts = cleaned.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty || !parts.every(_pkgNameRe.hasMatch)) return null;
    return parts.join(' ');
  }

  static ParsedLinuxCommand _run(String cmd) => ParsedLinuxCommand(
    call: ToolCall(tool: 'linux.run', text: cmd, args: {'command': cmd}),
  );
}
