// pcap_capture_bridge.dart — Puente de captura y validación PCAP sin root para Nano Mobile.
// QUÉ HACE: Gestiona el almacén seguro `captures/`, valida cabeceras mágicas PCAP/PCAPNG,
// sincroniza capturas hacia Kali PRoot (`/root/captures`) y extrae métricas con TShark/tcpdump.
// CÓMO FUNCIONA: Verifica bytes mágicos antes de procesar y delega en Termux o KaliManager.
// POR QUÉ: Garantiza que la IA y la terminal analicen evidencia de red real y no corrupta (< 199 líneas).
library;

import 'dart:io';
import '../../features/terminal/i_bin_executor.dart';
import 'kali_manager.dart';

/// Metadatos verificados de un archivo de captura de paquetes.
class PcapFileEntry {
  final String name;
  final String path;
  final int sizeBytes;
  final String format;
  final bool validHeader;

  const PcapFileEntry({
    required this.name,
    required this.path,
    required this.sizeBytes,
    required this.format,
    required this.validHeader,
  });
}

/// Puente entre capturas sin root (VpnService / PCAPdroid) y herramientas CLI (TShark/tcpdump).
class PcapCaptureBridge {
  const PcapCaptureBridge._();

  /// Resuelve y crea el directorio `captures` dentro de [baseDir].
  static Directory? ensureCapturesDir(String? baseDir) {
    if (baseDir == null || baseDir.isEmpty) return null;
    final dir = Directory('$baseDir/captures');
    try {
      if (!dir.existsSync()) dir.createSync(recursive: true);
      return dir;
    } catch (_) {
      return null;
    }
  }

  /// Verifica los primeros 4 bytes de [file] para confirmar formato PCAP o PCAPNG real.
  static (bool valid, String format) verifyMagicHeader(File file) {
    try {
      if (!file.existsSync() || file.lengthSync() < 24) {
        return (false, 'invalid/too-short');
      }
      final raf = file.openSync(mode: FileMode.read);
      try {
        final b = raf.readSync(4);
        if (b.length < 4) return (false, 'truncated');
        if ((b[0] == 0xd4 && b[1] == 0xc3 && b[2] == 0xb2 && b[3] == 0xa1) ||
            (b[0] == 0xa1 && b[1] == 0xb2 && b[2] == 0xc3 && b[3] == 0xd4)) {
          return (true, 'PCAP (microsec)');
        }
        if ((b[0] == 0x4d && b[1] == 0x3c && b[2] == 0xb2 && b[3] == 0xa1) ||
            (b[0] == 0xa1 && b[1] == 0xb2 && b[2] == 0x3c && b[3] == 0x4d)) {
          return (true, 'PCAP (nanosec)');
        }
        if (b[0] == 0x0a && b[1] == 0x0d && b[2] == 0x0d && b[3] == 0x0a) {
          return (true, 'PCAPNG');
        }
        return (false, 'unknown-magic');
      } finally {
        raf.closeSync();
      }
    } catch (_) {
      return (false, 'read-error');
    }
  }

  /// Lista todos los archivos `.pcap` y `.pcapng` dentro del directorio de capturas.
  static List<PcapFileEntry> listCaptures(String? baseDir) {
    final dir = ensureCapturesDir(baseDir);
    if (dir == null) return const [];
    final entries = <PcapFileEntry>[];
    try {
      for (final entity in dir.listSync()) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        final lower = name.toLowerCase();
        if (!lower.endsWith('.pcap') && !lower.endsWith('.pcapng')) continue;
        final (valid, fmt) = verifyMagicHeader(entity);
        entries.add(
          PcapFileEntry(
            name: name,
            path: entity.path,
            sizeBytes: entity.lengthSync(),
            format: fmt,
            validHeader: valid,
          ),
        );
      }
      entries.sort((a, b) => a.name.compareTo(b.name));
    } catch (_) {}
    return entries;
  }

  /// Sincroniza un archivo PCAP verificado hacia `/root/captures` de Kali PRoot si está instalado.
  static String? syncToKaliRoot(File pcapFile, KaliManager? kali) {
    final root = kali?.kaliRoot;
    if (root == null || kali?.isInstalled != true) return null;
    try {
      final guestDir = Directory('$root/root/captures');
      if (!guestDir.existsSync()) guestDir.createSync(recursive: true);
      final name = pcapFile.uri.pathSegments.last;
      pcapFile.copySync('${guestDir.path}/$name');
      return '/root/captures/$name';
    } catch (_) {
      return null;
    }
  }

  /// Analiza determinísticamente una captura usando `tshark` o `tcpdump -r`.
  static Future<int> analyzeCapture({
    required String fileName,
    required String? baseDir,
    required IBinExecutor? shell,
    required KaliManager? kali,
    required void Function(String line) onOut,
    required void Function(String line) onErr,
  }) async {
    final cleanName = fileName.trim();
    if (cleanName.isEmpty ||
        cleanName.contains('..') ||
        cleanName.contains('/') ||
        cleanName.contains(r'\')) {
      onErr('pcap: nombre de archivo inválido "$fileName".');
      return 1;
    }
    final dir = ensureCapturesDir(baseDir);
    if (dir == null) {
      onErr('pcap: directorio base de capturas no disponible.');
      return 1;
    }
    final file = File('${dir.path}/$cleanName');
    final (valid, format) = verifyMagicHeader(file);
    if (!valid) {
      onErr('pcap: "$cleanName" no existe o su cabecera es inválida ($format).');
      return 1;
    }

    onOut('Archivo verificado: $cleanName ($format, ${file.lengthSync()} bytes)');

    final usr = shell?.usrDir;
    if (shell != null && usr != null) {
      if (File('$usr/bin/tshark').existsSync()) {
        final res = await shell.execRootfs(
          '$usr/bin/tshark',
          ['-r', file.path, '-q', '-z', 'io,phs'],
          ldPreload: 'libnanoroot.so',
        );
        if (res.stdout.isNotEmpty) onOut(res.stdout);
        if (res.stderr.isNotEmpty) onErr(res.stderr);
        return res.exitCode;
      }
      if (File('$usr/bin/tcpdump').existsSync()) {
        final res = await shell.execRootfs(
          '$usr/bin/tcpdump',
          ['-nn', '-r', file.path, '-c', '40'],
          ldPreload: 'libnanoroot.so',
        );
        if (res.stdout.isNotEmpty) onOut(res.stdout);
        if (res.stderr.isNotEmpty) onErr(res.stderr);
        return res.exitCode;
      }
    }

    final guestPath = syncToKaliRoot(file, kali);
    if (guestPath != null && kali != null) {
      return kali.run(
        '/bin/bash',
        [
          '-c',
          'if command -v tshark >/dev/null 2>&1; then '
              'tshark -r "$guestPath" -q -z io,phs; '
              'elif command -v tcpdump >/dev/null 2>&1; then '
              'tcpdump -nn -r "$guestPath" -c 40; '
              'else echo "Instala tshark o tcpdump en Kali (apt install tshark tcpdump)"; exit 127; fi',
        ],
        onOut: onOut,
        onErr: onErr,
      );
    }

    onErr(
      'pcap: no se encontró tshark ni tcpdump. Instala en Termux o Kali.',
    );
    return 127;
  }
}
