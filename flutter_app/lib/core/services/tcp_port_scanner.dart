// tcp_port_scanner.dart — Escáner TCP connect concurrente acotado y banner grabbing sin root.
// QUÉ HACE: Ejecuta sondeos TCP connect (`Socket.connect`, equivalente a `nmap -sT`) en
//   lotes concurrentes acotados y lee opcionalmente el banner ASCII inicial del servicio.
// CÓMO FUNCIONA: Valida el host, procesa puertos en lotes de `maxConcurrency`, mide latencia
//   y cierra cada socket de forma determinista en `finally`.
// POR QUÉ EXISTE: Desacopla el escaneo TCP de `NetworkCapabilityManager` (< 120L, SRP).
library;

import 'dart:async';
import 'dart:io';

/// Resultado de la comprobación TCP connect sobre un puerto individual.
class TcpPortProbeResult {
  final int port;
  final bool open;
  final int elapsedMs;
  final String banner;

  const TcpPortProbeResult({
    required this.port,
    required this.open,
    required this.elapsedMs,
    this.banner = '',
  });
}

/// Motor de sondeo TCP connect concurrente compatible con Android sin root.
abstract final class TcpPortScanner {
  static Future<List<TcpPortProbeResult>> scan(
    String host, {
    required List<int> ports,
    Duration timeout = const Duration(milliseconds: 900),
    int maxConcurrency = 6,
    bool grabBanner = false,
  }) async {
    final cleanHost = host.trim();
    if (cleanHost.isEmpty ||
        !RegExp(r'^[a-zA-Z0-9.\-:]+$').hasMatch(cleanHost)) {
      throw ArgumentError('Host inválido para escaneo TCP: "$host"');
    }

    final validPorts = [for (final p in ports) if (p >= 1 && p <= 65535) p];
    final results = <TcpPortProbeResult>[];
    final batchSize = maxConcurrency.clamp(1, 16);
    for (var i = 0; i < validPorts.length; i += batchSize) {
      final slice = validPorts.sublist(
        i,
        (i + batchSize).clamp(0, validPorts.length),
      );
      final batch = await Future.wait(
        slice.map(
          (port) => _probePort(
            cleanHost,
            port,
            timeout: timeout,
            grabBanner: grabBanner,
          ),
        ),
      );
      results.addAll(batch);
    }
    return results;
  }

  static Future<TcpPortProbeResult> _probePort(
    String host,
    int port, {
    required Duration timeout,
    required bool grabBanner,
  }) async {
    final sw = Stopwatch()..start();
    Socket? sock;
    try {
      sock = await Socket.connect(host, port, timeout: timeout);
      sw.stop();
      final banner = grabBanner ? await _readBanner(sock) : '';
      return TcpPortProbeResult(
        port: port,
        open: true,
        elapsedMs: sw.elapsedMilliseconds,
        banner: banner,
      );
    } catch (_) {
      sw.stop();
      return TcpPortProbeResult(
        port: port,
        open: false,
        elapsedMs: sw.elapsedMilliseconds,
      );
    } finally {
      sock?.destroy();
    }
  }

  /// Lee los primeros bytes ASCII imprimibles que anuncie el servicio (SSH/SMTP/FTP).
  static Future<String> _readBanner(Socket sock) async {
    try {
      final chunk = await sock.first.timeout(const Duration(milliseconds: 280));
      return String.fromCharCodes(
        chunk.take(120).where((b) => b >= 32 && b <= 126),
      ).trim();
    } catch (_) {
      return '';
    }
  }
}
