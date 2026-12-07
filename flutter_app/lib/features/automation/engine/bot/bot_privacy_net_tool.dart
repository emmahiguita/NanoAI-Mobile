// bot_privacy_net_tool.dart — Auditor real Anti-Spyware, Privacidad DNS y Throttling/Bufferbloat.
// QUÉ HACE: (1) Invoca el canal nativo `privacy_net_audit` para detectar servicios de accesibilidad,
//   Device Admins, apps con permisos tipo spyware/sideload y estado real de DNS Privado y Wi-Fi;
//   (2) Mide velocidad real (Mbps), latencia, jitter y Bufferbloat para detectar retención o
//   saturación de red por ISP o dispositivos acaparando ancho de banda.
// CÓMO FUNCIONA: Usa MethodChannel + dart:io Socket/HttpClient con timeouts acotados y cierre
//   determinista en `finally` (cero simulaciones, cero root, < 199 líneas).
// POR QUÉ EXISTE: Da al dueño diagnóstico forense real contra spyware y saturación de su red.
library;

import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';

/// Herramientas defensivas reales de Anti-Spyware y diagnóstico de Throttling/Bufferbloat.
abstract final class BotPrivacyNetTool {
  static const MethodChannel _ch = MethodChannel('dev.nanoai.mobile/privacy_net_audit');

  /// Ejecuta auditoría real Anti-Spyware y Privacidad sobre el dispositivo Android actual.
  static Future<String> auditSpyware() async {
    if (!Platform.isAndroid) {
      return '[spyware] La auditoría nativa de permisos Android solo aplica en dispositivo móvil.';
    }
    try {
      final raw = await _ch.invokeMethod<dynamic>('auditPrivacyAndNet');
      if (raw is! Map) return '[spyware] El canal nativo no devolvió datos válidos.';
      final a11y = (raw['accessibilityServices'] as List?) ?? const [];
      final admins = (raw['deviceAdmins'] as List?) ?? const [];
      final dnsMode = raw['privateDnsMode']?.toString() ?? 'desconocido';
      final dnsHost = raw['privateDnsHost']?.toString() ?? '';
      final vpn = raw['vpnActive'] == true;
      final wifiIp = raw['wifiIpv4']?.toString() ?? '';
      final wifiGw = raw['wifiGateway']?.toString() ?? '';
      final wifiDns = ((raw['wifiDns'] as List?) ?? const []).join(', ');
      final rxMb = raw['totalRxMb'] ?? 0;
      final txMb = raw['totalTxMb'] ?? 0;
      final scanned = raw['scannedUserApps'] ?? 0;
      final sideload = raw['sideloadedApps'] ?? 0;
      final risky = (raw['riskyApps'] as List?) ?? const [];

      final buf = StringBuffer()
        ..writeln('=== AUDITORÍA REAL ANTI-SPYWARE Y PRIVACIDAD (Android sin root) ===')
        ..writeln('Apps de usuario analizadas: $scanned · Sideload/externas: $sideload')
        ..writeln('Servicios de Accesibilidad activos (${a11y.length}): '
            '${a11y.isEmpty ? "Ninguno [OK]" : a11y.join(" | ")}')
        ..writeln('Administradores de dispositivo (${admins.length}): '
            '${admins.isEmpty ? "Ninguno [OK]" : admins.join(" | ")}')
        ..writeln('DNS Privado (DoT): $dnsMode${dnsHost.isNotEmpty ? " ($dnsHost)" : ""}'
            '${dnsMode != "hostname" ? " [RIESGO: ISP puede ver/filtrar DNS]" : " [OK]"}')
        ..writeln('VPN activa: ${vpn ? "Sí" : "No"} · Wi-Fi real: ${wifiIp.isEmpty ? "N/A" : wifiIp}'
            ' · Gateway real: ${wifiGw.isEmpty ? "N/A" : wifiGw}')
        ..writeln('DNS del router Wi-Fi: ${wifiDns.isEmpty ? "N/A" : wifiDns}')
        ..writeln('Tráfico acumulado desde arranque: ↓ $rxMb MB / ↑ $txMb MB')
        ..writeln()
        ..writeln('=== APPS CON PERMISOS SENSIBLES OTORGADOS (${risky.length} detectadas) ===');

      if (risky.isEmpty) {
        buf.writeln('Sin combinaciones críticas de permisos spyware otorgados.');
      } else {
        for (final item in risky) {
          if (item is! Map) continue;
          final score = item['score'] ?? 0;
          final sev = (score is num && score >= 65) ? 'ALTO' : 'MEDIO';
          final perms = ((item['grantedPerms'] as List?) ?? const []).join(', ');
          buf.writeln(
            '- [$sev · $score/100] ${item['name']} (${item['package']})\n'
            '  Origen: ${item['installer']} · Permisos: $perms',
          );
        }
      }

      buf
        ..writeln()
        ..writeln('=== ACCIONES RECOMENDADAS ===');
      if (dnsMode != 'hostname') {
        buf.writeln('- Activa DNS Privado en Ajustes > Red > DNS Privado: dns.quad9.net o one.one.one.one');
      }
      if (a11y.isNotEmpty) {
        buf.writeln('- Revisa Accesibilidad: desactiva cualquier servicio que no reconozcas.');
      }
      if (risky.isNotEmpty) {
        buf.writeln('- Revoca micrófono/ubicación en segundo plano/SMS a apps no esenciales.');
      }
      return buf.toString().trim();
    } on PlatformException catch (e) {
      return '[spyware] Error nativo: ${e.message ?? e.code}';
    } catch (e) {
      return '[spyware] Error inesperado: $e';
    }
  }

  /// Mide latencia DNS, jitter TCP, velocidad real (Mbps) y Bufferbloat para detectar retención.
  static Future<String> auditNetworkThrottling() async {
    final dnsSystemMs = await _measureDnsMs('cloudflare.com');
    final cfTcp = await _measureTcpStats('1.1.1.1', 443, samples: 4);
    final q9Tcp = await _measureTcpStats('9.9.9.9', 443, samples: 3);
    final dl = await _measureDownloadAndBloat();

    final jitter = cfTcp.jitterMs;
    final bloatDelta = (dl.loadedMs > 0 && cfTcp.avgMs > 0) ? (dl.loadedMs - cfTcp.avgMs) : 0;
    final diagnosis = _diagnoseNetwork(
      dnsMs: dnsSystemMs,
      avgPingMs: cfTcp.avgMs,
      jitterMs: jitter,
      mbps: dl.mbps,
      bloatDeltaMs: bloatDelta,
    );

    final buf = StringBuffer()
      ..writeln('=== DIAGNÓSTICO REAL DE RED, THROTTLING Y BUFFERBLOAT ===')
      ..writeln('DNS del sistema (cloudflare.com): ${dnsSystemMs >= 0 ? "$dnsSystemMs ms" : "FALLÓ"}')
      ..writeln('TCP 1.1.1.1:443 -> prom ${cfTcp.avgMs} ms · min ${cfTcp.minMs} ms · jitter $jitter ms')
      ..writeln('TCP 9.9.9.9:443 -> prom ${q9Tcp.avgMs} ms · jitter ${q9Tcp.jitterMs} ms')
      ..writeln('Descarga real (2 MB Cloudflare): ${dl.mbps.toStringAsFixed(2)} Mbps (${dl.elapsedMs} ms)')
      ..writeln('Latencia bajo carga (Bufferbloat): ${dl.loadedMs} ms (delta +$bloatDelta ms)')
      ..writeln()
      ..writeln('=== VEREDICTO TÉCNICO ===')
      ..writeln(diagnosis)
      ..writeln()
      ..writeln('=== CÓMO LIBERAR TU RED EN TUS ROUTERS PROPIOS ===')
      ..writeln('1. Activa QoS / SQM (CAKE o fq_codel) en tu router para impedir que 1 equipo sature a los demás.')
      ..writeln('2. Fija DNS encriptado (DoT/DoH: 1.1.1.1 / 9.9.9.9) para evitar retención/filtrado DNS del ISP.')
      ..writeln('3. Separa 2.4 GHz (solo canales 1, 6 u 11) y usa 5 GHz para dispositivos prioritarios.');
    return buf.toString().trim();
  }

  static Future<int> _measureDnsMs(String host) async {
    final sw = Stopwatch()..start();
    try {
      await InternetAddress.lookup(host).timeout(const Duration(seconds: 4));
      sw.stop();
      return sw.elapsedMilliseconds;
    } catch (_) {
      return -1;
    }
  }

  static Future<_TcpStats> _measureTcpStats(String host, int port, {int samples = 3}) async {
    final times = <int>[];
    for (var i = 0; i < samples; i++) {
      final sw = Stopwatch()..start();
      Socket? sock;
      try {
        sock = await Socket.connect(host, port, timeout: const Duration(seconds: 3));
        sw.stop();
        times.add(sw.elapsedMilliseconds);
      } catch (_) {
        // Ignora muestra fallida y continúa con las restantes.
      } finally {
        sock?.destroy();
      }
    }
    if (times.isEmpty) return const _TcpStats(-1, -1, -1);
    times.sort();
    final avg = (times.reduce((a, b) => a + b) / times.length).round();
    final jitter = times.last - times.first;
    return _TcpStats(avg, times.first, jitter);
  }

  static Future<_DlResult> _measureDownloadAndBloat() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    final sw = Stopwatch()..start();
    var bytes = 0;
    var loadedMs = -1;
    try {
      final req = await client
          .getUrl(Uri.parse('https://speed.cloudflare.com/__down?bytes=2000000'))
          .timeout(const Duration(seconds: 6));
      final res = await req.close().timeout(const Duration(seconds: 12));
      final bloatFuture = Future<void>.delayed(const Duration(milliseconds: 250), () async {
        loadedMs = (await _measureTcpStats('1.1.1.1', 443, samples: 1)).avgMs;
      });
      await for (final chunk in res.timeout(const Duration(seconds: 12))) {
        bytes += chunk.length;
      }
      await bloatFuture;
      sw.stop();
      final secs = sw.elapsedMilliseconds / 1000.0;
      final mbps = secs > 0 ? (bytes * 8.0) / (secs * 1000000.0) : 0.0;
      return _DlResult(mbps, sw.elapsedMilliseconds, loadedMs);
    } catch (_) {
      sw.stop();
      return _DlResult(0.0, sw.elapsedMilliseconds, loadedMs);
    } finally {
      client.close(force: true);
    }
  }

  static String _diagnoseNetwork({
    required int dnsMs,
    required int avgPingMs,
    required int jitterMs,
    required double mbps,
    required int bloatDeltaMs,
  }) {
    if (mbps <= 0.1 && avgPingMs < 0) return 'CRÍTICO: Sin salida a Internet o bloqueado por VPN/firewall.';
    final issues = <String>[];
    if (dnsMs > 120) issues.add('DNS lento ($dnsMs ms): posible retención o sobrecarga del DNS del ISP.');
    if (bloatDeltaMs > 80) issues.add('Bufferbloat alto (+$bloatDeltaMs ms): el router encola tráfico sin QoS.');
    if (jitterMs > 40) issues.add('Jitter elevado ($jitterMs ms): congestión Wi-Fi o competencia de otros equipos.');
    if (mbps < 10.0) issues.add('Ancho de banda bajo (${mbps.toStringAsFixed(1)} Mbps): revisar límite ISP o saturación LAN.');
    if (issues.isEmpty) {
      return 'SALUDABLE: Sin señales de throttling ni bufferbloat severo (${mbps.toStringAsFixed(1)} Mbps, ping $avgPingMs ms).';
    }
    return issues.map((e) => '- $e').join('\n');
  }
}

final class _TcpStats {
  final int avgMs, minMs, jitterMs;
  const _TcpStats(this.avgMs, this.minMs, this.jitterMs);
}

final class _DlResult {
  final double mbps;
  final int elapsedMs, loadedMs;
  const _DlResult(this.mbps, this.elapsedMs, this.loadedMs);
}
