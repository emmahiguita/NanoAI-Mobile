// network_diagnostics.dart — Diagnóstico determinista de red (DNS, TCP, TLS/SNI).
//
// QUÉ HACE: Inspecciona interfaces locales y evalúa paso a paso dónde falla o
// qué latencia presenta una ruta hacia un host sin consumir tokens de IA.
// POR QUÉ: Permite a la terminal (`net status`, `net diagnose`) y futuros bots
// detectar fallos de DNS, bloqueo IP/puerto o interceptación TLS (< 130 líneas).
library;

import 'dart:io';
import '../terminal_types.dart';

/// Utilidades de diagnóstico determinista de conectividad para la terminal.
class NetworkDiagnostics {
  const NetworkDiagnostics._();

  /// Lista interfaces de red activas e IPs locales del dispositivo.
  static Future<void> printStatus(void Function(String, Ln) out) async {
    out('=== Estado de Conectividad Local ===', Ln.header);
    try {
      final interfaces = await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.any,
      );
      if (interfaces.isEmpty) {
        out('  Sin interfaces de red activas (modo avión o desconectado).', Ln.warn);
        return;
      }
      for (final iface in interfaces) {
        final addrs = iface.addresses.map((a) => a.address).join(', ');
        out('  • ${iface.name}: $addrs', Ln.success);
      }
    } catch (e) {
      out('  Error consultando interfaces: $e', Ln.stderr);
    }
  }

  /// Ejecuta diagnóstico escalonado: 1) DNS, 2) TCP :443, 3) TLS/SNI.
  static Future<void> diagnose(
    String rawHost,
    void Function(String, Ln) out,
  ) async {
    final host = rawHost.trim().isEmpty ? 'api.github.com' : rawHost.trim();
    if (!RegExp(r'^[a-zA-Z0-9.\-:]+$').hasMatch(host)) {
      out('net diagnose: host inválido "$host".', Ln.stderr);
      return;
    }

    out('=== Diagnóstico de Ruta: $host ===', Ln.header);

    // 1. Resolución DNS
    final dnsWatch = Stopwatch()..start();
    List<InternetAddress> addrs;
    try {
      addrs = await InternetAddress.lookup(
        host,
      ).timeout(const Duration(seconds: 4));
      dnsWatch.stop();
      if (addrs.isEmpty) {
        out('  [FAIL] DNS sin registros para $host', Ln.stderr);
        return;
      }
      out(
        '  [OK] DNS -> ${addrs.first.address} (${dnsWatch.elapsedMilliseconds} ms)',
        Ln.success,
      );
    } catch (e) {
      dnsWatch.stop();
      out(
        '  [FAIL] DNS falló en ${dnsWatch.elapsedMilliseconds} ms: $e',
        Ln.stderr,
      );
      out('  Diagnóstico: bloqueo DNS o sin conectividad.', Ln.warn);
      return;
    }

    // 2. Conexión TCP puerto 443
    final tcpWatch = Stopwatch()..start();
    Socket? tcp;
    try {
      tcp = await Socket.connect(
        addrs.first,
        443,
        timeout: const Duration(seconds: 4),
      );
      tcpWatch.stop();
      out(
        '  [OK] TCP :443 conectado (${tcpWatch.elapsedMilliseconds} ms)',
        Ln.success,
      );
    } catch (e) {
      tcpWatch.stop();
      out(
        '  [FAIL] TCP :443 rechazado/timeout (${tcpWatch.elapsedMilliseconds} ms): $e',
        Ln.stderr,
      );
      out('  Diagnóstico: IP o puerto 443 bloqueado/inalcanzable.', Ln.warn);
      return;
    } finally {
      await tcp?.close();
    }

    // 3. Handshake TLS / SNI
    final tlsWatch = Stopwatch()..start();
    SecureSocket? tls;
    try {
      tls = await SecureSocket.connect(
        host,
        443,
        timeout: const Duration(seconds: 5),
      );
      tlsWatch.stop();
      final cert = tls.peerCertificate;
      out(
        '  [OK] TLS/SNI válido (${tlsWatch.elapsedMilliseconds} ms) | Emisor: ${cert?.issuer ?? "N/D"}',
        Ln.success,
      );
      out('  Veredicto: ruta directa estable.', Ln.info);
    } catch (e) {
      tlsWatch.stop();
      out(
        '  [FAIL] TLS/SNI falló (${tlsWatch.elapsedMilliseconds} ms): $e',
        Ln.stderr,
      );
      out(
        '  Diagnóstico: posible inspección TLS, bloqueo SNI o certificado inválido.',
        Ln.warn,
      );
    } finally {
      await tls?.close();
    }
  }
}
