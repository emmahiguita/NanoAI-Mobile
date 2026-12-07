import 'dart:io';
import 'rootfs_env.dart';
import 'rootfs_manager.dart';

/// Construye los mapas de variables de entorno para procesos y workers.
///
/// Centraliza la resolución de PATH, HOME, TMPDIR, entorno Termux y
/// `LD_PRELOAD` para que [ShellExecutor], [ShellProcessRunner] y
/// [ShellWorkerRunner] compartan exactamente las mismas reglas sin duplicación.
class ShellEnvBuilder {
  /// AND-009: Path base de último recurso fuera de Android (tests/desktop).
  static String get fallbackBaseDir {
    if (Platform.isWindows) {
      final local = Platform.environment['LOCALAPPDATA'] ?? Directory.systemTemp.path;
      return '$local\\NanoAI';
    }
    return '/data/data/dev.nanoai.mobile/files/nano';
  }

  /// Entry-point trusted path en Android o shell nativo en Windows.
  static String get shPath =>
      Platform.isWindows ? 'powershell.exe' : '/system/bin/sh';

  final RootfsManager _rootfs;

  /// Crea un constructor de entorno ligado al [rootfs] compartido.
  const ShellEnvBuilder(this._rootfs);

  /// Entorno mínimo para comandos BusyBox vía Nanoshell o fallback.
  ///
  /// Sin `PATH` ni `HOME`, `busybox_main` no resuelve applets ni archivos.
  Map<String, String> buildDefault(String? baseDir) {
    final base = baseDir ?? fallbackBaseDir;
    if (Platform.isWindows) {
      return <String, String>{
        ...Platform.environment,
        'HOME': base,
        'TERM': 'xterm-256color',
      };
    }
    return {
      'HOME': base,
      'PATH': '$base:/system/bin:/system/xbin',
      'TMPDIR': '$base/tmp',
      'SHELL': shPath,
      'TERM': 'xterm-256color',
      'LANG': 'en_US.UTF-8',
      'USER': 'nanoai',
    };
  }

  /// Variables de entorno compatibles con Termux para paquetes `.deb`.
  Map<String, String> buildLinux(String? baseDir) {
    final base = baseDir ?? fallbackBaseDir;
    final usr = _rootfs.usrDir ?? '$base/usr';
    return RootfsEnv.build(usr: usr, base: base, appPid: pid);
  }

  /// Combina el entorno base, el entorno Linux (si rootfs está instalado)
  /// y las variables adicionales solicitadas por el caller para `Process.start`.
  Map<String, String> buildForStream({
    required String baseDir,
    Map<String, String>? extraEnv,
  }) {
    if (Platform.isWindows) {
      return <String, String>{
        ...Platform.environment,
        'HOME': baseDir,
        'TERM': 'xterm-256color',
        ...?extraEnv,
      };
    }
    return <String, String>{
      'HOME': baseDir,
      'PATH': '$baseDir:/system/bin:/system/xbin',
      'TMPDIR': '$baseDir/tmp',
      'SHELL': shPath,
      'TERM': 'xterm-256color',
      'LANG': 'en_US.UTF-8',
      if (_rootfs.isInstalled) ...buildLinux(baseDir),
      ...?extraEnv,
    };
  }

  /// Construye el entorno para ejecuciones en el worker `:nanoshell`.
  ///
  /// Cuando se especifica [ldPreload], expone `LD_PRELOAD`, `NANO_ROOTFS` y
  /// `LD_LIBRARY_PATH` para que el binario PIE resuelva sus librerías Termux.
  Map<String, String> buildForWorker({
    required String? baseDir,
    Map<String, String>? extraEnv,
    String? ldPreload,
  }) {
    final baseEnv =
        _rootfs.isInstalled ? buildLinux(baseDir) : buildDefault(baseDir);
    final effectiveEnv = Map<String, String>.from(baseEnv);
    if (extraEnv != null) effectiveEnv.addAll(extraEnv);

    if (ldPreload != null && ldPreload.isNotEmpty) {
      effectiveEnv['LD_PRELOAD'] = ldPreload;
      if (_rootfs.isInstalled && _rootfs.usrDir != null) {
        effectiveEnv['NANO_ROOTFS'] = _rootfs.usrDir!;
        effectiveEnv['LD_LIBRARY_PATH'] = '${_rootfs.usrDir}/lib';
      } else if (baseDir != null) {
        effectiveEnv['NANO_ROOTFS'] = baseDir;
      }
    }
    return effectiveEnv;
  }
}
