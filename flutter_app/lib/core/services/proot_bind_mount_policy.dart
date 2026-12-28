import 'dart:io';

/// QUÉ HACE:
/// Centraliza la construcción y validación de seguridad de bind mounts y
/// argumentos `proot` para ejecutar rootfs Linux (Ubuntu/Kali/Debian) en Android.
///
/// CÓMO FUNCIONA:
/// Unifica en un solo punto la recolección de mounts (`/dev`, `/proc`, `/sys`,
/// `/usr/termux`, almacenamiento compartido) y la validación contra path traversal,
/// caracteres de control y allowlist estricta antes de invocar `proot`.
///
/// POR QUÉ:
/// Elimina la duplicación y divergencia de reglas que existía entre `exec()` y
/// `buildProotArgs()` en [ProotManager] (donde `buildProotArgs` omitía la
/// verificación de `..`/`\x00` y `exec()` rechazaba `/data/user/` y `/sdcard`).
abstract final class ProotBindMountPolicy {
  /// Recolecta los bind mounts estándar seguros disponibles en el dispositivo.
  static List<String> collectDefaultBinds({String? usrDir}) {
    final binds = <String>['/dev', '/proc', '/sys'];
    for (final opt in const ['/dev/pts', '/dev/shm']) {
      if (Directory(opt).existsSync()) binds.add(opt);
    }
    if (usrDir != null && usrDir.isNotEmpty && Directory(usrDir).existsSync()) {
      binds.add('$usrDir:/usr/termux');
    }
    for (final storagePath in const ['/sdcard', '/storage/emulated/0']) {
      if (Directory(storagePath).existsSync()) {
        binds.add('$storagePath:/sdcard');
        binds.add('$storagePath:/storage/emulated/0');
        binds.add('$storagePath:/root/storage');
        binds.add('$storagePath:/home/nanoai/storage');
        break;
      }
    }
    return binds;
  }

  /// Valida cada bind mount contra traversal, caracteres de control, allowlist y existencia.
  /// Devuelve `null` si todo es válido, o un mensaje de error auditable si falla.
  static String? validateBinds(
    List<String> binds, {
    String? usrDir,
    String? baseDir,
  }) {
    final allowedPaths = <String>[
      '/dev',
      '/proc',
      '/sys',
      '/data/data/',
      '/data/user/',
      '/sdcard',
      '/storage',
      Directory.systemTemp.path,
    ];

    for (final bind in binds) {
      final parts = bind.split(':');
      if (parts.isEmpty || parts.first.isEmpty) {
        return 'Security: bind mount formato inválido: "$bind"';
      }
      final src = parts.first;
      if (src.contains('..') || src.contains('\x00') || src.contains('\n')) {
        return 'Security: bind mount contiene caracteres de control: "$src"';
      }
      final normalized = src.replaceAll(RegExp(r'/+'), '/');
      if (normalized != src) {
        return 'Security: bind mount contiene paths normalizados inválidos: "$src"';
      }

      var isAllowed = allowedPaths.any(src.startsWith);
      if (!isAllowed && usrDir != null && src.startsWith(usrDir)) {
        isAllowed = true;
      }
      if (!isAllowed && baseDir != null && src == baseDir) {
        isAllowed = true;
      }
      if (!isAllowed) {
        return 'Security: bind mount "$src" no está en allowlist';
      }

      if (!src.startsWith('/dev') &&
          !src.startsWith('/proc') &&
          !src.startsWith('/sys')) {
        if (!Directory(src).existsSync() && !File(src).existsSync()) {
          return 'Security: bind mount "$src" no existe';
        }
      }
    }
    return null;
  }

  /// Construye los argumentos finales `[prootPath, -0, -r, rootfs, ...]` tras validar.
  static List<String> buildCommand({
    required String prootPath,
    required String rootfs,
    required String command,
    required List<String> args,
    required List<String> binds,
    required String workDir,
    Map<String, String>? env,
  }) {
    final prootArgs = <String>['-0', '--link2symlink', '-r', rootfs, '-w', workDir];
    for (final bind in binds) {
      prootArgs
        ..add('-b')
        ..add(bind);
    }
    final effectiveEnv = <String, String>{
      'HOME': '/root',
      'PATH': '/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin',
      'TERM': 'xterm-256color',
      'LANG': 'en_US.UTF-8',
      ...?env,
    };
    prootArgs
      ..add('/usr/bin/env')
      ..add('-i');
    for (final entry in effectiveEnv.entries) {
      prootArgs.add('${entry.key}=${entry.value}');
    }
    prootArgs
      ..add(command)
      ..addAll(args);
    return [prootPath, ...prootArgs];
  }
}
