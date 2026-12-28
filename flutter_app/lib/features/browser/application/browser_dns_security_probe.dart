// browser_dns_security_probe.dart — Auditoría real de postura DNS vía DoH (SPF/DMARC/CAA/DNSSEC).
// QUÉ HACE: Consulta registros TXT (SPF), _dmarc (DMARC), CAA y el bit AD (DNSSEC) de un
//   dominio usando DNS-over-HTTPS JSON sin root ni dependencias externas.
// CÓMO FUNCIONA: Realiza peticiones HTTPS paralelas a cloudflare-dns.com/dns-query con
//   timeouts acotados y cierre determinista de HttpClient en finally.
// POR QUÉ EXISTE: Amplía la auditoría defensiva web en < 140L respetando SRP/SOLID.
library;

import 'dart:convert';
import 'dart:io';

import '../domain/browser_security_audit_model.dart';

/// Sonda defensiva de registros de seguridad DNS (SPF, DMARC, CAA, DNSSEC) vía DoH.
abstract final class BrowserDnsSecurityProbe {
  static const _dohHost = 'cloudflare-dns.com';

  /// Audita [host] y devuelve hallazgos listos para anexar a `BrowserSecurityAuditReport`.
  static Future<List<SecurityHeaderFinding>> probe(String host) async {
    final clean = host.trim().toLowerCase();
    // No consultar DoH sobre IPs literales.
    if (clean.isEmpty || InternetAddress.tryParse(clean) != null) {
      return const [];
    }
    final domain = clean.startsWith('www.') ? clean.substring(4) : clean;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final results = await Future.wait([
        _query(client, domain, 'TXT'),
        _query(client, '_dmarc.$domain', 'TXT'),
        _query(client, domain, 'CAA'),
      ]);
      final txtRes = results[0];
      final dmarcRes = results[1];
      final caaRes = results[2];
      if (txtRes == null && dmarcRes == null && caaRes == null) {
        return const [];
      }

      final findings = <SecurityHeaderFinding>[];
      final dnssecOk = (txtRes?['AD'] == true) || (caaRes?['AD'] == true);
      findings.add(
        SecurityHeaderFinding(
          name: 'DNSSEC (DoH AD)',
          value: dnssecOk ? 'validado' : 'no validado',
          severity: dnssecOk ? AuditSeverity.ok : AuditSeverity.info,
          detail: dnssecOk
              ? 'Dominio firmado y validado con DNSSEC.'
              : 'Sin firma DNSSEC verificada (recomendado contra spoofing DNS).',
        ),
      );

      final spf = _answers(txtRes)
          .where((v) => v.toLowerCase().contains('v=spf1'))
          .firstOrNull;
      findings.add(
        SecurityHeaderFinding(
          name: 'DNS SPF',
          value: spf ?? 'ausente',
          severity: spf != null ? AuditSeverity.ok : AuditSeverity.warn,
          detail: spf != null
              ? 'Política SPF presente: ${_clip(spf)}'
              : 'Sin registro SPF en $domain (riesgo de suplantación de correo).',
        ),
      );

      final dmarc = _answers(dmarcRes)
          .where((v) => v.toLowerCase().contains('v=dmarc1'))
          .firstOrNull;
      final weakDmarc = dmarc != null && dmarc.toLowerCase().contains('p=none');
      findings.add(
        SecurityHeaderFinding(
          name: 'DNS DMARC',
          value: dmarc ?? 'ausente',
          severity: dmarc == null
              ? AuditSeverity.warn
              : (weakDmarc ? AuditSeverity.info : AuditSeverity.ok),
          detail: dmarc == null
              ? 'Sin registro _dmarc.$domain.'
              : weakDmarc
                  ? 'DMARC en modo monitoreo (p=none): ${_clip(dmarc)}'
                  : 'Política DMARC activa: ${_clip(dmarc)}',
        ),
      );

      final caa = _answers(caaRes);
      findings.add(
        SecurityHeaderFinding(
          name: 'DNS CAA',
          value: caa.isEmpty ? 'ausente' : '${caa.length} registro(s)',
          severity: caa.isNotEmpty ? AuditSeverity.ok : AuditSeverity.info,
          detail: caa.isNotEmpty
              ? 'Autoridades TLS restringidas: ${_clip(caa.join("; "))}'
              : 'Sin registros CAA (cualquier CA pública podría emitir TLS).',
        ),
      );
      return findings;
    } catch (_) {
      return const [];
    } finally {
      client.close(force: true);
    }
  }

  static Future<Map<String, dynamic>?> _query(
    HttpClient client,
    String name,
    String type,
  ) async {
    try {
      final uri = Uri.https(_dohHost, '/dns-query', {'name': name, 'type': type});
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 4));
      req.headers.set('Accept', 'application/dns-json');
      final res = await req.close().timeout(const Duration(seconds: 4));
      if (res.statusCode != 200) {
        await res.drain<void>();
        return null;
      }
      final body = await res.transform(utf8.decoder).join().timeout(
        const Duration(seconds: 4),
      );
      final parsed = jsonDecode(body);
      return parsed is Map<String, dynamic> ? parsed : null;
    } catch (_) {
      return null;
    }
  }

  static List<String> _answers(Map<String, dynamic>? doc) {
    final list = doc?['Answer'];
    if (list is! List) return const [];
    return [
      for (final item in list)
        if (item is Map && item['data'] != null)
          item['data'].toString().replaceAll('"', '').trim(),
    ];
  }

  static String _clip(String v) => v.length <= 96 ? v : '${v.substring(0, 96)}…';
}
