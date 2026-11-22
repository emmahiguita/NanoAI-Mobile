import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'nano_runtime_api.dart';
import 'nanoshell_ffi.dart';
import 'rootfs_manager.dart';
import 'shell_env_builder.dart';

/// Resultado de la inicialización de rutas y binarios base para [ShellExecutor].
class ShellBootstrapState {
  final String baseDir;
  final String assetBinDir;

  const ShellBootstrapState({
    required this.baseDir,
    required this.assetBinDir,
  });
}

/// Prepara el directorio base, limpia temporales huérfanos, carga `Nanoshell`
/// y extrae los binarios bootstrap (`bash` + `toybox` con symlinks).
///
/// Separa la lógica de arranque de la ejecución de comandos para mantener
/// [ShellExecutor] enfocado en coordinar llamadas.
class ShellBootstrapper {
  static const List<String> _busyBoxApplets = [
    'ls', 'cat', 'echo', 'mkdir', 'rm', 'cp', 'mv', 'touch', 'chmod', 'chown',
    'ps', 'kill', 'top', 'free', 'df', 'du', 'mount', 'umount', 'grep', 'find',
    'wc', 'head', 'tail', 'sort', 'uniq', 'cut', 'tr', 'tar', 'gzip', 'gunzip',
    'xz', 'bzip2', 'unzip', 'zip', 'wget', 'ping', 'netstat', 'nslookup',
    'ifconfig', 'route', 'vi', 'sed', 'awk', 'diff', 'patch', 'stat', 'file',
    'which', 'xargs', 'id', 'whoami', 'uname', 'hostname', 'uptime', 'date',
    'sleep', 'env', 'clear', 'reset', 'tee', 'test', 'expr', 'true', 'false',
    'yes', 'seq',
  ];

  final RootfsManager _rootfs;

  /// Crea el bootstrapper conectado al [rootfs] del sistema.
  const ShellBootstrapper(this._rootfs);

  /// Ejecuta la secuencia idempotente de arranque y devuelve las rutas activas.
  ///
  /// Orden: resolver `baseDir` → limpiar huérfanos → cargar `libnanoshell.so`
  /// → extraer assets (best-effort) → verificar rootfs instalado.
  Future<ShellBootstrapState> bootstrap() async {
    final baseDir = await _resolveBaseDir();
    _cleanupOrphanWorkerFiles(baseDir);
    await _loadNanoshell();
    await _extractBootstrapAssets(baseDir);

    try {
      await _rootfs.checkInstalled();
    } catch (_) {
      // Sin acceso a filesystem: rootfs no disponible.
    }

    return ShellBootstrapState(baseDir: baseDir, assetBinDir: baseDir);
  }

  /// Resuelve `files/nano/` desde Android o usa el fallback en tests/desktop.
  Future<String> _resolveBaseDir() async {
    try {
      final dir = await NanoRuntimeApi.instance.getFilesDir();
      if (dir != null && dir.isNotEmpty) return dir;
    } catch (_) {
      // AND-009: Fallback sin MethodChannel (tests, desktop).
    }
    return ShellEnvBuilder.fallbackBaseDir;
  }

  /// Elimina archivos `worker_*` residuales de ejecuciones previas abortadas.
  void _cleanupOrphanWorkerFiles(String baseDir) {
    try {
      final dir = Directory(baseDir);
      if (!dir.existsSync()) return;
      for (final entity in dir.listSync()) {
        final name = entity.path.split(Platform.pathSeparator).last;
        if (name.startsWith('worker_out_') ||
            name.startsWith('worker_err_') ||
            name.startsWith('worker_rc_')) {
          try {
            entity.deleteSync();
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  /// Carga `libnanoshell.so` para ejecución real vía BusyBox/worker.
  Future<void> _loadNanoshell() async {
    try {
      Nanoshell.instance.load();
      if (Nanoshell.instance.isLoaded) {
        await Nanoshell.instance.loadConfig();
        debugPrint(
          '[shell_executor] Nanoshell cargado, BusyBox real disponible',
        );
      }
    } catch (e) {
      debugPrint('[shell_executor] Nanoshell no disponible: $e');
    }
  }

  /// Extrae `bash` y `toybox` de assets y crea symlinks para sus applets.
  ///
  /// Si falla, no bloquea: el worker Nanoshell sigue cubriendo la ejecución.
  Future<void> _extractBootstrapAssets(String assetBinDir) async {
    try {
      await _extractAsset('assets/bin/bash', '$assetBinDir/bash');
      await _extractAsset('assets/bin/toybox', '$assetBinDir/toybox');
      await NanoRuntimeApi.instance.makeExecutable('$assetBinDir/bash');
      await NanoRuntimeApi.instance.makeExecutable('$assetBinDir/toybox');
      await _setupBusyBoxSymlinks(assetBinDir);
    } catch (_) {
      // Sin assets: solo se pierde el fallback Process.start().
    }
  }

  Future<void> _extractAsset(String assetPath, String destPath) async {
    final dest = File(destPath);
    if (dest.existsSync()) return;
    try {
      final data = await rootBundle.load(assetPath);
      await dest.writeAsBytes(data.buffer.asUint8List());
    } catch (e) {
      debugPrint('[shell_executor] ERROR extrayendo asset $assetPath: $e');
      rethrow;
    }
  }

  /// Crea symlinks con `Link.create()` (syscall nativo) porque `Process.run`
  /// recibe Permission denied por SELinux en Android.
  Future<void> _setupBusyBoxSymlinks(String assetBinDir) async {
    final toybox = '$assetBinDir/toybox';
    for (final applet in _busyBoxApplets) {
      try {
        final link = Link('$assetBinDir/$applet');
        if (!await link.exists()) {
          await link.create(toybox);
        }
      } catch (_) {
        // Symlink no soportado (ej. FAT32/exFAT); fallback vía bash exec -a.
      }
    }
  }
}
