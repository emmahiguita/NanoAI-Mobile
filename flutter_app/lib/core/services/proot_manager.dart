import 'dart:io';
import 'package:flutter/services.dart' show rootBundle;

import 'nano_runtime_api.dart';
import 'proot_bind_mount_policy.dart';
import '../../features/terminal/i_bin_executor.dart';

/// QUÉ HACE:
/// Orquesta la inicialización y ejecución de comandos dentro de un rootfs Linux
/// aislado (Kali, Ubuntu, Debian) usando `proot` (chroot sin permisos root).
///
/// CÓMO FUNCIONA:
/// Extrae el binario `assets/bin/proot`, prepara el directorio `/root`, valida
/// los bind mounts mediante [ProotBindMountPolicy] y delega el streaming al
/// ejecutor [IBinExecutor] rastreando procesos activos por `tag`.
///
/// POR QUÉ:
/// Mantiene la responsabilidad única de orquestación (< 150 líneas) y unifica
/// la política de seguridad entre `exec()` y `buildProotArgs()`.
class ProotManager {
  final IBinExecutor _shell;
  final Set<String> _activeTags = {};
  String? _prootPath;
  String? _nativeLibDir;
  bool _ready = false;
  bool get isReady => _ready;

  ProotManager(this._shell);

  /// Resuelve `libproot.so` en `nativeLibraryDir` (SELinux W^X) o extrae `assets/bin/proot`.
  Future<void> init() async {
    if (_ready) return;
    try {
      final nativeDir = await NanoRuntimeApi.instance.getNativeLibDir();
      if (nativeDir != null && nativeDir.isNotEmpty) {
        _nativeLibDir = nativeDir;
        final nativeProot = File('$nativeDir/libproot.so');
        if (nativeProot.existsSync()) {
          _prootPath = nativeProot.path;
          _ready = true;
          return;
        }
      }
      final binDir = await NanoRuntimeApi.instance.getFilesDir();
      if (binDir == null || binDir.isEmpty) return;

      final dest = '$binDir/proot';
      final f = File(dest);
      if (!f.existsSync()) {
        final data = await rootBundle.load('assets/bin/proot');
        await f.writeAsBytes(data.buffer.asUint8List());
      }
      await NanoRuntimeApi.instance.makeExecutable(dest);
      _prootPath = dest;
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  /// Ejecuta un comando dentro de [rootfs] vía `proot`, con streaming y timeout.
  Future<int> exec({
    required String rootfs,
    required String command,
    List<String> args = const [],
    Map<String, String>? env,
    List<String> bindMounts = const [],
    String workDir = '/root',
    void Function(String line)? onOut,
    void Function(String line)? onErr,
    Duration timeout = const Duration(seconds: 120),
    String? tag,
  }) async {
    if (!_ready) await init();
    if (!_ready || _prootPath == null) {
      onErr?.call('proot: no disponible');
      return 127;
    }

    // Garantiza que `/root` exista dentro del rootfs para evitar ENOENT en chdir.
    final homeDir = Directory('$rootfs/root');
    if (!homeDir.existsSync()) {
      await homeDir.create(recursive: true);
    }

    final binds = [
      ...ProotBindMountPolicy.collectDefaultBinds(usrDir: _shell.usrDir),
      ...bindMounts,
    ];
    final violation = ProotBindMountPolicy.validateBinds(
      binds,
      usrDir: _shell.usrDir,
      baseDir: _shell.baseDir,
    );
    if (violation != null) {
      onErr?.call(violation);
      return 127;
    }

    final full = ProotBindMountPolicy.buildCommand(
      prootPath: _prootPath!,
      rootfs: rootfs,
      command: command,
      args: args,
      binds: binds,
      workDir: workDir,
      env: env,
    );

    final prootTmpDir = '${_shell.baseDir ?? '/data/local/tmp'}/tmp';
    Directory(prootTmpDir).createSync(recursive: true);

    final effectiveTag = tag ?? 'proot_${DateTime.now().microsecondsSinceEpoch}';
    _activeTags.add(effectiveTag);
    try {
      return await _shell.stream(
        full.first,
        full.sublist(1),
        env: _prootEnv(prootTmpDir),
        onOut: onOut,
        onErr: onErr,
        timeout: timeout,
        trackTag: effectiveTag,
      );
    } finally {
      _activeTags.remove(effectiveTag);
    }
  }

  /// Mata todos los procesos `proot` activos lanzados por este manager.
  void killAll() {
    for (final tag in List.of(_activeTags)) {
      _shell.killTag(tag);
    }
    _activeTags.clear();
  }

  /// Mata un proceso específico de `proot` por su tag.
  bool killByTag(String tag) {
    _activeTags.remove(tag);
    return _shell.killTag(tag);
  }

  /// Construye `[prootPath, ...args]` validado para shells PTY interactivos.
  List<String>? buildProotArgs({
    required String rootfs,
    required String command,
    List<String> args = const [],
    Map<String, String>? env,
    List<String>? bindMounts,
    String workDir = '/root',
  }) {
    if (!_ready || _prootPath == null) return null;
    final binds = [
      ...ProotBindMountPolicy.collectDefaultBinds(usrDir: _shell.usrDir),
      ...?bindMounts,
    ];
    final violation = ProotBindMountPolicy.validateBinds(
      binds,
      usrDir: _shell.usrDir,
      baseDir: _shell.baseDir,
    );
    if (violation != null) return null;

    return ProotBindMountPolicy.buildCommand(
      prootPath: _prootPath!,
      rootfs: rootfs,
      command: command,
      args: args,
      binds: binds,
      workDir: workDir,
      env: env,
    );
  }

  /// Ejecuta `bash` interactivo dentro de [rootfs], con fallback a `/bin/sh`.
  Future<int> shell({
    required String rootfs,
    Map<String, String>? env,
    List<String> bindMounts = const [],
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) {
    final hasBash =
        File('$rootfs/bin/bash').existsSync() ||
        File('$rootfs/usr/bin/bash').existsSync();
    return exec(
      rootfs: rootfs, command: hasBash ? '/bin/bash' : '/bin/sh',
      args: const [], env: env, bindMounts: bindMounts, onOut: onOut, onErr: onErr,
    );
  }

  Map<String, String> _prootEnv(String tmpDir) => {
    if (_nativeLibDir != null) 'LD_LIBRARY_PATH': _nativeLibDir!,
    if (_nativeLibDir != null) 'PROOT_LOADER': '$_nativeLibDir/libproot-loader.so',
    'PROOT_TMP_DIR': tmpDir,
    'PROOT_NO_SECCOMP': '1',
  };
}
