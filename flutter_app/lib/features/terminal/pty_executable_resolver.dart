import 'dart:io';
import '../../core/services/rootfs_manager.dart';
import 'i_bin_executor.dart';

/// Resuelve rutas absolutas de binarios para sesiones PTY explorando
/// rootfs, shell base, directorios de usuario ($HOME/bin) y sistema.
class PtyExecutableResolver {
  const PtyExecutableResolver._();

  /// Resuelve la ruta ejecutable para el comando solicitado en [argv].
  static List<String>? resolve(
    List<String> argv, {
    RootfsManager? rootfs,
    IBinExecutor? shell,
  }) {
    if (argv.isEmpty) return null;
    final executable = argv.first;
    if (executable.startsWith('/') && File(executable).existsSync()) {
      if (executable != 'bash' &&
          executable != 'sh' &&
          _isShebangScript(executable)) {
        final shellBinPath = _resolveShellBinary(rootfs: rootfs, shell: shell);
        if (shellBinPath != null) {
          return [shellBinPath, executable, ...argv.skip(1)];
        }
      }
      return argv;
    }

    final candidates = <String>[];
    final shellBase = shell?.baseDir;
    if (executable == 'agy' && shellBase != null && shellBase.isNotEmpty) {
      // `agy` es un cliente generado por Nano: una ruta canónica evita usar
      // wrappers antiguos o abrir variantes duplicadas desde el rootfs.
      candidates.add('$shellBase/agy');
    }
    final usr = rootfs?.usrDir;
    if (usr != null && usr.isNotEmpty) {
      candidates.addAll([
        '$usr/bin/$executable',
        '$usr/bin/applets/$executable',
        '$usr/sbin/$executable',
        '$usr/libexec/$executable',
        '$usr/../bin/$executable',
      ]);
    }
    final shellBin = shell?.binDir;
    if (shellBin != null && shellBin.isNotEmpty) {
      candidates.add('$shellBin/$executable');
    }
    if (shellBase != null && shellBase.isNotEmpty) {
      candidates.addAll([
        '$shellBase/home/bin/$executable',
        '$shellBase/bin/$executable',
        '$shellBase/$executable',
      ]);
    }

    if (Platform.isAndroid) {
      candidates.addAll([
        '/system/bin/$executable',
        '/system/xbin/$executable',
      ]);
    } else {
      candidates.addAll([
        '/bin/$executable',
        '/usr/bin/$executable',
        '/usr/local/bin/$executable',
      ]);
    }

    for (final candidate in candidates) {
      try {
        if (File(candidate).existsSync()) {
          if (executable != 'bash' &&
              executable != 'sh' &&
              _isShebangScript(candidate)) {
            final shellBinPath = _resolveShellBinary(
              rootfs: rootfs,
              shell: shell,
            );
            if (shellBinPath != null) {
              return [shellBinPath, candidate, ...argv.skip(1)];
            }
          }
          return [candidate, ...argv.skip(1)];
        }
      } catch (_) {}
    }

    if (executable == 'bash') {
      final sh = _resolveSystemSh();
      if (sh != null) return [sh, ...argv.skip(1)];
    }

    return argv;
  }

  /// Comprueba si el archivo comienza con `#!` (script interpretado).
  static bool _isShebangScript(String path) {
    try {
      final raf = File(path).openSync(mode: FileMode.read);
      try {
        final header = raf.readSync(2);
        return header.length == 2 && header[0] == 0x23 && header[1] == 0x21;
      } finally {
        raf.closeSync();
      }
    } catch (_) {
      return false;
    }
  }

  /// Resuelve el binario ELF de `bash` (si rootfs existe) o `/system/bin/sh`
  /// para ejecutar scripts sin bloqueos SELinux en `app_data_file`.
  static String? _resolveShellBinary({
    RootfsManager? rootfs,
    IBinExecutor? shell,
  }) {
    final usr = rootfs?.usrDir;
    if (usr != null && usr.isNotEmpty && File('$usr/bin/bash').existsSync()) {
      return '$usr/bin/bash';
    }
    return _resolveSystemSh();
  }

  static String? _resolveSystemSh() {
    const shFallbacks = ['/system/bin/sh', '/bin/sh', '/usr/bin/sh'];
    for (final sh in shFallbacks) {
      try {
        if (File(sh).existsSync()) return sh;
      } catch (_) {}
    }
    return null;
  }
}
