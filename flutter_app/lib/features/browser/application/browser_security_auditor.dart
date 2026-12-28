// browser_security_auditor.dart — Auditoría real de Seguridad Web y Red sin simulaciones.
// QUÉ HACE: Ejecuta comprobaciones reales sobre el sitio abierto en Nano Browser: resolución
//   DNS, cabeceras HTTP/CORS/CSP, certificado TLS X.509 (`SecureSocket`), sondeo de puertos
//   TCP (`NetworkCapabilityManager`), higiene de cookies nativas y contenido mixto en el DOM.
// CÓMO FUNCIONA: Valida primero la URI con [BrowserSecurityFirewall] contra SSRF; luego corre
//   las sondas de red en paralelo con timeouts cortos y liberación determinista en `finally`.
// POR QUÉ EXISTE: Entrega auditoría de red y hacking ético defensivo 100% real (< 199 líneas).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../../../core/services/network_capability_manager.dart';
import '../domain/browser_security_audit_model.dart';
import '../domain/browser_security_header_analyzer.dart';
import '../domain/browser_service_snapshot.dart';
import '../infrastructure/browser_security_firewall.dart';
import 'browser_dns_security_probe.dart';

/// Ejecutor de auditorías reales de red, TLS, cabeceras y DOM para Nano Browser.
class BrowserSecurityAuditor {
  const BrowserSecurityAuditor._();

  static const List<int> _webAuditPorts = [21, 22, 53, 80, 443, 3306, 5432, 8080, 8443];

  /// Lanza la auditoría completa sobre [pageUrl] y opcionalmente sobre [controller] vivo.
  static Future<BrowserSecurityAuditReport> audit({
    required String pageUrl,
    InAppWebViewController? controller,
    List<BrowserCookieEntry> knownCookies = const [],
  }) async {
    final uri = Uri.tryParse(pageUrl.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty) {
      return BrowserSecurityAuditReport(
        targetUrl: pageUrl,
        host: uri?.host ?? '',
        scheme: uri?.scheme ?? '',
        auditedAt: DateTime.now(),
        blockedByFirewall: true,
        firewallReason: 'URL inválida o esquema no auditable (solo http/https).',
      );
    }

    // Guardia anti-SSRF obligatoria: bloquea loopback/RFC1918 antes de abrir cualquier socket.
    final fw = BrowserSecurityFirewall.evaluateUri(uri);
    if (!fw.isAllowed) {
      return BrowserSecurityAuditReport(
        targetUrl: pageUrl,
        host: uri.host,
        scheme: uri.scheme,
        auditedAt: DateTime.now(),
        blockedByFirewall: true,
        firewallReason: fw.reason ?? 'Origen restringido por firewall.',
      );
    }

    final host = uri.host;
    final port = uri.hasPort ? uri.port : (uri.scheme == 'https' ? 443 : 80);

    // Ejecutamos sondas reales independientes en paralelo para evitar cuellos de botella.
    final dnsFuture = _lookupDns(host);
    final dnsSecFuture = BrowserDnsSecurityProbe.probe(host);
    final httpFuture = _probeHttp(uri);
    final tlsFuture = uri.scheme == 'https' ? _probeTls(host, port) : Future.value(null);
    final portsFuture = NetworkCapabilityManager.scanTcpPorts(
      host,
      ports: _webAuditPorts,
      timeout: const Duration(milliseconds: 650),
      grabBanner: true,
    );
    final cookiesFuture = _resolveCookies(pageUrl, knownCookies);
    final domFuture = controller != null ? _probeDom(controller) : Future.value(null);

    final ips = await dnsFuture;
    final dnsSecFindings = await dnsSecFuture;
    final (statusCode, headers) = await httpFuture;
    final tls = await tlsFuture;
    final ports = await portsFuture;
    final cookies = await cookiesFuture;
    final dom = await domFuture;

    return BrowserSecurityAuditReport(
      targetUrl: pageUrl,
      host: host,
      scheme: uri.scheme,
      auditedAt: DateTime.now(),
      statusCode: statusCode,
      resolvedIps: ips,
      headerFindings: [
        ...BrowserSecurityHeaderAnalyzer.analyzeHeaders(headers, scheme: uri.scheme),
        ...dnsSecFindings,
      ],
      tlsInfo: tls,
      tcpPorts: ports,
      cookieWarnings: BrowserSecurityHeaderAnalyzer.auditCookies(cookies, scheme: uri.scheme),
      domHygiene: dom,
    );
  }

  static Future<List<String>> _lookupDns(String host) async {
    try {
      final list = await InternetAddress.lookup(host).timeout(const Duration(seconds: 4));
      return list.map((a) => a.address).toSet().toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<(int, Map<String, String>)> _probeHttp(Uri uri) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final req = await client.headUrl(uri).timeout(const Duration(seconds: 5));
      req.followRedirects = false;
      final res = await req.close().timeout(const Duration(seconds: 5));
      final map = <String, String>{};
      res.headers.forEach((name, values) => map[name.toLowerCase()] = values.join(', '));
      await res.drain<void>();
      return (res.statusCode, map);
    } catch (_) {
      return (0, const <String, String>{});
    } finally {
      client.close(force: true);
    }
  }

  static Future<TlsCertificateInfo> _probeTls(String host, int port) async {
    SecureSocket? sock;
    try {
      sock = await SecureSocket.connect(host, port, timeout: const Duration(seconds: 5));
      final cert = sock.peerCertificate;
      if (cert == null) {
        return const TlsCertificateInfo(verified: false, error: 'El servidor no presentó X.509.');
      }
      final days = cert.endValidity.difference(DateTime.now()).inDays;
      final sha1Hex = cert.sha1.map((b) => b.toRadixString(16).padLeft(2, '0')).join(':');
      return TlsCertificateInfo(
        verified: days >= 0,
        subject: cert.subject,
        issuer: cert.issuer,
        validFrom: cert.startValidity,
        validTo: cert.endValidity,
        daysRemaining: days,
        sha1Hex: sha1Hex,
        error: days < 0 ? 'Certificado expirado (${-days} días)' : null,
      );
    } catch (e) {
      return TlsCertificateInfo(verified: false, error: '$e');
    } finally {
      await sock?.close();
    }
  }

  static Future<List<BrowserCookieEntry>> _resolveCookies(
    String url,
    List<BrowserCookieEntry> fallback,
  ) async {
    if (fallback.isNotEmpty) return fallback;
    try {
      final list = await CookieManager.instance().getCookies(url: WebUri(url));
      return [
        for (final c in list)
          BrowserCookieEntry(
            name: c.name,
            value: '${c.value ?? ''}',
            domain: c.domain ?? '',
            path: c.path ?? '/',
            isHttpOnly: c.isHttpOnly ?? false,
            isSecure: c.isSecure ?? false,
            sameSite: c.sameSite?.toString() ?? '',
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  static Future<DomSecurityHygiene?> _probeDom(InAppWebViewController ctrl) async {
    try {
      final raw = await ctrl.evaluateJavascript(
        source: BrowserSecurityHeaderAnalyzer.domHygieneScript,
      );
      final map = raw is String ? jsonDecode(raw) : raw;
      if (map is! Map) return null;
      return DomSecurityHygiene(
        mixedContentCount: (map['mixed'] as num?)?.toInt() ?? 0,
        insecureFormCount: (map['httpForms'] as num?)?.toInt() ?? 0,
        inlineScriptCount: (map['inlineScripts'] as num?)?.toInt() ?? 0,
        fingerprintingSignals: ((map['signals'] as List?) ?? const []).map((e) => '$e').toList(),
      );
    } catch (_) {
      return null;
    }
  }
}
