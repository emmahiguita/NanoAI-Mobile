part of 'bot_privacy_net_tool.dart';

// bot_network_throttling_probe.part.dart — Sonda real de DNS, jitter TCP, velocidad y Bufferbloat.
//
// QUÉ HACE:
// Mide latencia DNS del sistema, jitter TCP (`1.1.1.1:443` / `9.9.9.9:443`), descarga real de 2 MB
// y latencia bajo carga (Bufferbloat) para diagnosticar throttling o congestión LAN/ISP.
//
// CÓMO FUNCIONA:
// Usa `dart:io` (`InternetAddress.lookup`, `Socket.connect`, `HttpClient`) con timeouts acotados
// y cierre determinista en `finally`.
//
// POR QUÉ EXISTE:
// Mantiene `bot_privacy_net_tool.dart` separado por responsabilidad y < 130 líneas (SRP).

Future<String> _runNetworkThrottlingAudit() async {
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
  return (StringBuffer()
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
        ..writeln('3. Separa 2.4 GHz (solo canales 1, 6 u 11) y usa 5 GHz para dispositivos prioritarios.'))
      .toString()
      .trim();
}

Future<int> _measureDnsMs(String host) async {
  final sw = Stopwatch()..start();
  try {
    await InternetAddress.lookup(host).timeout(const Duration(seconds: 4));
    sw.stop();
    return sw.elapsedMilliseconds;
  } catch (_) {
    return -1;
  }
}

Future<_TcpStats> _measureTcpStats(String host, int port, {int samples = 3}) async {
  final times = <int>[];
  for (var i = 0; i < samples; i++) {
    final sw = Stopwatch()..start();
    Socket? sock;
    try {
      sock = await Socket.connect(host, port, timeout: const Duration(seconds: 3));
      sw.stop();
      times.add(sw.elapsedMilliseconds);
    } catch (_) {
    } finally {
      sock?.destroy();
    }
  }
  if (times.isEmpty) return const _TcpStats(-1, -1, -1);
  times.sort();
  final avg = (times.reduce((a, b) => a + b) / times.length).round();
  return _TcpStats(avg, times.first, times.last - times.first);
}

Future<_DlResult> _measureDownloadAndBloat() async {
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
    return _DlResult(secs > 0 ? (bytes * 8.0) / (secs * 1000000.0) : 0.0, sw.elapsedMilliseconds, loadedMs);
  } catch (_) {
    sw.stop();
    return _DlResult(0.0, sw.elapsedMilliseconds, loadedMs);
  } finally {
    client.close(force: true);
  }
}

String _diagnoseNetwork({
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

final class _TcpStats {
  final int avgMs, minMs, jitterMs;
  const _TcpStats(this.avgMs, this.minMs, this.jitterMs);
}

final class _DlResult {
  final double mbps;
  final int elapsedMs, loadedMs;
  const _DlResult(this.mbps, this.elapsedMs, this.loadedMs);
}
