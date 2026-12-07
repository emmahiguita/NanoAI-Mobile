// alpine_manager.dart — Gestor ligero de Alpine Linux ARM64 sin root vía PRoot.
//
// QUÉ HACE:
// Descarga, verifica (SHA-256), extrae y ejecuta comandos/shells dentro de un
// rootfs oficial de Alpine Linux ARM64 (~3.8 MB) usando PRoot sin privilegios root.
//
// CÓMO FUNCIONA:
// 1. Descarga `alpine-minirootfs-3.24.4-aarch64.tar.gz` desde dl-cdn.alpinelinux.org.
// 2. Valida integridad criptográfica con `sha256File` (fail-closed).
// 3. Extrae atómicamente en `.Alpine-staging` y promueve a `files/distros/Alpine`.
// 4. Configura `/etc/resolv.conf` para habilitar `apk add` desde el primer arranque.
//
// POR QUÉ EXISTE:
// Ofrece un entorno Linux completo con gestor `apk` (Python, Node, Git, nmap,
// herramientas de auditoría) consumiendo ~4 MB de descarga y mínima RAM en móvil.
import 'dart:io';
import 'package:flutter/foundation.dart' show debugPrint;

import 'nano_runtime_api.dart';
import 'proot_manager.dart';
import 'sha256_file.dart';
import '../../features/terminal/i_bin_executor.dart';

class AlpineManager {
  /// Imagen oficial Alpine Linux 3.24.4 ARM64 minirootfs (~3.84 MB).
  static const rootfsUrl =
      'https://dl-cdn.alpinelinux.org/alpine/v3.24/releases/aarch64/alpine-minirootfs-3.24.4-aarch64.tar.gz';

  /// Suma SHA-256 oficial verificada en `latest-releases.yaml` de Alpine.
  static const expectedSha256 =
      '4b14c18f7e90a063b61462ea1462a5732c154bf6adad594974fe6487cd98a8de';

  static const _criticalPaths = [
    'bin/sh',
    'sbin/apk',
    'etc/os-release',
    'etc/apk/repositories',
  ];

  final ProotManager _proot;
  final IBinExecutor _shell;
  final void Function(String msg)? onLog;

  String? _distDir;
  String? _alpineRoot;
  bool _installed = false;
  bool _downloading = false;

  AlpineManager({
    required ProotManager proot,
    required IBinExecutor shell,
    this.onLog,
  }) : _proot = proot,
       _shell = shell;

  bool get isInstalled => _installed;
  bool get isDownloading => _downloading;
  String? get alpineRoot => _alpineRoot;

  /// Termina cualquier proceso PRoot activo lanzado por este gestor.
  void stop() => _proot.killAll();

  /// Comprueba la integridad mínima del rootfs en disco (soporta symlinks absolutos PRoot).
  Future<bool> checkInstalled() async {
    if (_alpineRoot == null) await _resolveDirs();
    if (_alpineRoot == null) return false;
    for (final rel in _criticalPaths) {
      if (!_existsInRootfs(_alpineRoot!, rel)) return _installed = false;
    }
    return _installed = true;
  }

  /// Descarga, valida SHA-256 y extrae atómicamente el rootfs Alpine ARM64.
  Future<bool> install(void Function(String stage, int pct) onProgress) async {
    if (_installed) return true;
    if (_downloading) return false;
    if (_alpineRoot == null) await _resolveDirs();
    if (_alpineRoot == null || _distDir == null) return false;

    final tarball = '$_distDir/alpine-minirootfs-arm64.tar.gz';
    final stagingDir = '$_distDir/.Alpine-staging';
    _downloading = true;
    onProgress('download', 0);

    try {
      await NanoRuntimeApi.instance.downloadFile(rootfsUrl, tarball);
      onProgress('download', 100);

      final tarballFile = File(tarball);
      if (!tarballFile.existsSync()) {
        _log('Error: tarball de Alpine no encontrado tras la descarga.');
        onProgress('error', 0);
        return false;
      }

      onProgress('verify', 0);
      if (await sha256File(tarball) != expectedSha256) {
        _log('SEGURIDAD: SHA-256 inválido para Alpine.');
        _rmQuietly(tarballFile);
        onProgress('error', 0);
        return false;
      }
      onProgress('verify', 100);

      onProgress('extract', 0);
      _rmQuietly(Directory(stagingDir));
      Directory(stagingDir).createSync(recursive: true);

      final tarBin = File('/system/bin/tar').existsSync() ? '/system/bin/tar' : 'tar';
      final res = await _shell.bash(
        '$tarBin -xzf "$tarball" -C "$stagingDir"',
        timeout: const Duration(minutes: 2),
      );
      if (res.exitCode != 0 ||
          _criticalPaths.any((p) => !_existsInRootfs(stagingDir, p))) {
        _log('Extracción Alpine fallida (${res.exitCode}): ${res.stderr}');
        _rmQuietly(Directory(stagingDir));
        onProgress('error', 0);
        return false;
      }

      _rmQuietly(Directory(_alpineRoot!));
      Directory(stagingDir).renameSync(_alpineRoot!);
      onProgress('extract', 100);

      try {
        await File(
          '$_alpineRoot/etc/resolv.conf',
        ).writeAsString('nameserver 8.8.8.8\nnameserver 1.1.1.1\n');
      } catch (_) {}
      _rmQuietly(tarballFile);

      _installed = await checkInstalled();
      onProgress('done', _installed ? 100 : 0);
      return _installed;
    } catch (e) {
      _log('Error instalando Alpine: $e');
      onProgress('error', 0);
      return false;
    } finally {
      _downloading = false;
    }
  }

  /// Ejecuta un comando dentro de Alpine vía PRoot con streaming.
  Future<int> run(
    String command,
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    if (!_installed && !await checkInstalled()) {
      onErr?.call('alpine: no instalado. Ejecuta "alpine install" primero.');
      return 1;
    }
    return _proot.exec(
      rootfs: _alpineRoot!,
      command: command,
      args: args,
      onOut: onOut,
      onErr: onErr,
    );
  }

  /// Abre una shell interactiva `/bin/sh` dentro de Alpine vía PRoot.
  Future<int> shell({
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) => run('/bin/sh', const ['-l'], onOut: onOut, onErr: onErr);

  Future<void> _resolveDirs() async {
    try {
      final base = await NanoRuntimeApi.instance.getFilesDir();
      if (base != null && base.isNotEmpty) {
        _distDir = '$base/distros';
        _alpineRoot = '$_distDir/Alpine';
      }
    } catch (_) {
      _distDir = null;
      _alpineRoot = null;
    }
  }

  void _rmQuietly(FileSystemEntity e) {
    try {
      if (e.existsSync()) e.deleteSync(recursive: true);
    } catch (_) {}
  }

  bool _existsInRootfs(String root, String rel) =>
      File('$root/$rel').existsSync() || Link('$root/$rel').existsSync();

  void _log(String msg) {
    debugPrint('[AlpineManager] $msg');
    onLog?.call(msg);
  }
}
