// kali_installer.dart — Descarga, verificación SHA-256 y extracción atómica de Kali PRoot.
// QUÉ HACE: Ejecuta el pipeline de instalación del rootfs Kali NetHunter ARM64 con checksum
//   verificado (dinámico contra SHA256SUMS oficial + pin fail-closed) y staging atómico.
// CÓMO FUNCIONA: Descarga el tarball, valida SHA-256 en streaming, extrae con `xz -dc | tar -x`
//   en `.kali-staging`, verifica binarios críticos, promueve atómicamente y configura DNS.
// POR QUÉ EXISTE: Separa la lógica de instalación de `KaliManager` para mantener < 199L (SRP).
library;

import 'dart:io';

import '../../features/terminal/i_bin_executor.dart';
import 'kali_checksum_resolver.dart';
import 'nano_runtime_api.dart';
import 'sha256_file.dart';

/// Instalador atómico y fail-closed del rootfs de Kali NetHunter ARM64.
abstract final class KaliInstaller {
  /// Descarga, verifica y extrae [rootfsUrl] en [kaliRoot] usando [distDir] como staging.
  static Future<bool> install({
    required String rootfsUrl,
    required String fallbackSha256,
    required String distDir,
    required String kaliRoot,
    required IBinExecutor shell,
    required void Function(String stage, int pct) onProgress,
    required void Function(String msg) log,
  }) async {
    final tarball = '$distDir/kalifs-arm64.tar.xz';
    onProgress('download', 0);

    try {
      await NanoRuntimeApi.instance.downloadFile(rootfsUrl, tarball);
      onProgress('download', 100);

      final (expectedHash, source) = await KaliChecksumResolver.resolve(
        fallbackSha256: fallbackSha256,
      );
      if (expectedHash.isEmpty) {
        log('ERROR: SHA256 del rootfs no disponible. Instalación abortada (fail-closed).');
        onProgress('error', 0);
        return false;
      }

      onProgress('verify', 0);
      log('Verifying rootfs integrity (SHA256 · $source)...');
      final tarballFile = File(tarball);
      if (!tarballFile.existsSync()) {
        log('Error: tarball not found after download');
        return false;
      }
      final actualHash = await sha256File(tarball);
      if (actualHash != expectedHash) {
        log('SECURITY: Rootfs checksum mismatch! ($source)');
        log('  Expected: $expectedHash');
        log('  Got:      $actualHash');
        try {
          tarballFile.deleteSync();
        } catch (_) {}
        onProgress('error', 0);
        return false;
      }
      log('Rootfs integrity verified (SHA256).');
      onProgress('verify', 100);

      onProgress('extract', 0);
      final stagingDir = '$distDir/.kali-staging';
      _deleteQuietly(Directory(stagingDir));
      Directory(stagingDir).createSync(recursive: true);

      log('Extrayendo Kali rootfs (~200 MB, puede tardar ~2-3 min)...');
      final bashResult = await shell.bash(
        'cd "$stagingDir" && xz -dc "$tarball" | tar -x',
        timeout: const Duration(minutes: 5),
      );
      if (bashResult.exitCode != 0) {
        log('Extracción fallida (exit=${bashResult.exitCode}): ${bashResult.stderr}');
        _deleteQuietly(Directory(stagingDir));
        return false;
      }

      const criticalPaths = ['bin/bash', 'bin/sh', 'usr/bin/apt-get'];
      for (final rel in criticalPaths) {
        if (!File('$stagingDir/$rel').existsSync()) {
          log('Staging incompleto: falta $rel. Abortando.');
          _deleteQuietly(Directory(stagingDir));
          return false;
        }
      }

      _deleteQuietly(Directory(kaliRoot));
      Directory(stagingDir).renameSync(kaliRoot);
      onProgress('extract', 100);

      try {
        await File('$kaliRoot/etc/resolv.conf')
            .writeAsString('nameserver 8.8.8.8\nnameserver 1.1.1.1\n');
      } catch (_) {}
      try {
        File(tarball).deleteSync();
      } catch (_) {}
      return true;
    } catch (e) {
      log('Error: $e');
      onProgress('error', 0);
      return false;
    }
  }

  static void _deleteQuietly(Directory dir) {
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    } catch (_) {}
  }
}
