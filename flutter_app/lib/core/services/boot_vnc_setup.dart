import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'package:nanoai/core/services/boot_vnc_symlinks.dart';

/// Configura e inspecciona el entorno gráfico X11/VNC dentro del rootfs Nano.
///
/// Conecta `BootOrchestrator` con los binarios y wrappers requeridos por `Xvnc`
/// (`xkbcomp` y `libandroid-shmem.so`), delegando la reparación de symlinks en
/// `BootVncSymlinks`.
class BootVncSetup {
  const BootVncSetup({BootVncSymlinks symlinks = const BootVncSymlinks()})
    : _symlinks = symlinks;

  final BootVncSymlinks _symlinks;

  /// Verifica si el entorno gráfico (`Xvnc`, `openbox`, libs X11 y XKB) está listo.
  bool isDesktopReady(String? usr) {
    if (usr == null) return false;

    final libDir = Directory('$usr/lib');
    final evdevFile = File('$usr/share/X11/xkb/rules/evdev');
    final hasXcb =
        libDir.existsSync() &&
        libDir.listSync().any(
          (entry) => entry.path.split('/').last.startsWith('libxcb.so'),
        );

    return File('$usr/bin/Xvnc').existsSync() &&
        File('$usr/bin/openbox').existsSync() &&
        File('${libDir.path}/libpng16.so').existsSync() &&
        File('${libDir.path}/libbrotlidec.so').existsSync() &&
        File('${libDir.path}/libandroid-support.so').existsSync() &&
        hasXcb &&
        _existsAny([
          '${libDir.path}/libexpat.so.1',
          '${libDir.path}/libexpat.so',
        ]) &&
        _existsAny([
          '${libDir.path}/libfontconfig.so.1',
          '${libDir.path}/libfontconfig.so',
        ]) &&
        _existsAny([
          '${libDir.path}/libXfont2.so.2',
          '${libDir.path}/libXfont2.so',
          '${libDir.path}/libxfont2.so.2',
          '${libDir.path}/libxfont2.so',
        ]) &&
        evdevFile.existsSync() &&
        evdevFile.lengthSync() > 200;
  }

  /// Prepara symlinks y wrappers necesarios para arrancar `Xvnc` sin errores XKB.
  Future<void> prepare(String? usr) async {
    if (usr == null || !File('$usr/bin/Xvnc').existsSync()) return;

    try {
      debugPrint('[boot] preparing VNC environment...');
      _symlinks.ensureCompatibilityLinks(usr);
      _symlinks.ensureXkbSymlinks(usr);
      await _installXkbcompWrapper(usr);
      await _installShmemShim(usr);
      debugPrint('[boot] VNC environment ready (xkbcomp wrapper + shmem)');
    } catch (e) {
      debugPrint('[boot] VNC setup error: $e');
    }
  }

  /// Aplica permisos 755 al binario indicado (best-effort en dispositivos Android).
  void chmodExecutable(String path) {
    try {
      Process.runSync('chmod', ['755', path]);
    } catch (_) {}
  }

  bool _existsAny(List<String> paths) =>
      paths.any((path) => File(path).existsSync());

  Future<void> _installXkbcompWrapper(String usr) async {
    try {
      final data = await rootBundle.load('assets/exe/xkbcomp');
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      if (bytes.length < 50000) {
        debugPrint('[boot] invalid xkbcomp asset (${bytes.length} bytes)');
        return;
      }

      for (final loc in ['$usr/xkbcomp.real', '$usr/xkbcomp']) {
        final file = File(loc);
        if (file.existsSync() && file.lengthSync() >= 50000) continue;
        file.writeAsBytesSync(bytes);
        chmodExecutable(loc);
        debugPrint('[boot] xkbcomp deployed at $loc (${bytes.length} bytes)');
      }

      // Usa la ruta real [usr] en lugar de /data/user/0/... fijo para soportar perfiles multiusuario.
      final escapedUsr = usr.replaceAll('"', '\\"');
      final wrapper = File('$usr/bin/xkbcomp');
      wrapper.writeAsStringSync('''#!/system/bin/sh
PREFIX="$escapedUsr"
IN="\$PREFIX/tmp/xkbcomp-\$\$.stdin"
LOG="\$PREFIX/tmp/xkbcomp.log"
export LD_LIBRARY_PATH="\$PREFIX/lib:/system/lib64"
export XKB_CONFIG_ROOT="\$PREFIX/share/X11/xkb"
export NANO_ROOTFS="\$PREFIX"
echo "--- xkbcomp call ---" >> "\$LOG"
echo "args: \$@" >> "\$LOG"
cat > "\$IN"
/system/bin/linker64 "\$PREFIX/xkbcomp.real" "\$@" < "\$IN" >> "\$LOG" 2>&1
RC=\$?
echo "rc=\$RC" >> "\$LOG"
rm -f "\$IN"
exit \$RC
''');
      chmodExecutable(wrapper.path);
      debugPrint('[boot] xkbcomp wrapper deployed at ${wrapper.path}');
    } catch (e) {
      debugPrint('[boot] xkbcomp wrapper error: $e');
    }
  }

  Future<void> _installShmemShim(String usr) async {
    try {
      final data = await rootBundle.load('assets/exe/libandroid-shmem.so');
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      if (bytes.length < 1000) {
        debugPrint(
          '[boot] invalid libandroid-shmem asset (${bytes.length} bytes)',
        );
        return;
      }

      final loc = '$usr/lib/libandroid-shmem.so';
      File(loc).writeAsBytesSync(bytes);
      debugPrint(
        '[boot] libandroid-shmem shim deployed at $loc (${bytes.length} bytes)',
      );
    } catch (e) {
      debugPrint('[boot] libandroid-shmem asset error: $e');
    }
  }
}
