// browser_security_header_analyzer.dart — Evaluador puro de cabeceras HTTP y Cookies reales.
// QUÉ HACE: Analiza cabeceras reales de respuesta HTTP (HSTS, CSP, XFO, XCTO, CORS,
//   Referrer-Policy, Permissions-Policy, fuga Server/X-Powered-By) y banderas de cookies.
// CÓMO FUNCIONA: Recibe un mapa en minúsculas de cabeceras reales y [BrowserCookieEntry]
//   nativos del WebView, clasificando cada regla por severidad sin inventar valores.
// POR QUÉ EXISTE: Aplica SRP separando reglas defensivas puras de la E/S de sockets (< 199 líneas).
library;

import 'browser_security_audit_model.dart';
import 'browser_service_snapshot.dart';

/// Analizador estático de cabeceras de seguridad HTTP y atributos reales de cookies.
class BrowserSecurityHeaderAnalyzer {
  const BrowserSecurityHeaderAnalyzer._();

  /// Script ligero de auditoría pasiva DOM (contenido mixto, forms HTTP y APIs sensibles).
  static const String domHygieneScript = r'''(() => {
    const isHttps = location.protocol === 'https:';
    const els = Array.from(document.querySelectorAll('img[src],script[src],iframe[src],link[href]'));
    const mixed = isHttps ? els.filter(e => ((e.src || e.href || '').toLowerCase()).startsWith('http://')).length : 0;
    const httpForms = Array.from(document.querySelectorAll('form')).filter(f => (f.action || '').toLowerCase().startsWith('http://')).length;
    const inlineScripts = document.querySelectorAll('script:not([src])').length;
    const signals = [];
    if (window.RTCPeerConnection) signals.push('WebRTC');
    if (navigator.geolocation) signals.push('Geolocation');
    if (navigator.clipboard) signals.push('Clipboard');
    if (document.cookie && document.cookie.length > 0) signals.push('JS-Cookies');
    return JSON.stringify({mixed, httpForms, inlineScripts, signals});
  })()''';

  /// Evalúa las cabeceras HTTP reales capturadas para [scheme] (`http` o `https`).
  static List<SecurityHeaderFinding> analyzeHeaders(
    Map<String, String> lowerHeaders, {
    required String scheme,
  }) {
    final out = <SecurityHeaderFinding>[];
    String? h(String key) => lowerHeaders[key.toLowerCase()];

    // HSTS solo aplica sobre HTTPS y previene ataques SSL-stripping.
    final hsts = h('strict-transport-security');
    if (scheme == 'https') {
      out.add(SecurityHeaderFinding(
        name: 'Strict-Transport-Security',
        value: hsts ?? 'ausente',
        severity: hsts == null ? AuditSeverity.warn : AuditSeverity.ok,
        detail: hsts ?? 'Falta HSTS en origen HTTPS (riesgo de downgrade HTTP).',
      ));
    }

    // CSP mitiga XSS e inyección; detecta directivas permisivas reales.
    final csp = h('content-security-policy');
    if (csp == null || csp.isEmpty) {
      out.add(const SecurityHeaderFinding(
        name: 'Content-Security-Policy',
        value: 'ausente',
        severity: AuditSeverity.warn,
        detail: 'Sin cabecera CSP declarada.',
      ));
    } else {
      final weak = <String>[
        if (csp.contains("'unsafe-inline'")) 'unsafe-inline',
        if (csp.contains("'unsafe-eval'")) 'unsafe-eval',
        if (RegExp(r'(^|\s)\*(\s|;|$)').hasMatch(csp)) 'wildcard *',
      ];
      out.add(SecurityHeaderFinding(
        name: 'Content-Security-Policy',
        value: csp,
        severity: weak.isEmpty ? AuditSeverity.ok : AuditSeverity.warn,
        detail: weak.isEmpty
            ? 'CSP presente sin directivas débiles comunes.'
            : 'CSP incluye directivas permisivas: ${weak.join(", ")}.',
      ));
    }

    final xfo = h('x-frame-options');
    final hasFrameAncestors = csp?.toLowerCase().contains('frame-ancestors') == true;
    out.add(SecurityHeaderFinding(
      name: 'X-Frame-Options',
      value: xfo ?? (hasFrameAncestors ? 'cubierto por CSP frame-ancestors' : 'ausente'),
      severity: (xfo != null || hasFrameAncestors) ? AuditSeverity.ok : AuditSeverity.warn,
      detail: xfo ?? (hasFrameAncestors ? 'Protegido vía CSP frame-ancestors.' : 'Sin protección anti-clickjacking.'),
    ));

    final xcto = h('x-content-type-options');
    final nosniff = xcto?.toLowerCase() == 'nosniff';
    out.add(SecurityHeaderFinding(
      name: 'X-Content-Type-Options',
      value: xcto ?? 'ausente',
      severity: nosniff ? AuditSeverity.ok : AuditSeverity.warn,
      detail: nosniff ? 'nosniff activo.' : 'Se recomienda X-Content-Type-Options: nosniff.',
    ));

    final cors = h('access-control-allow-origin');
    final corsCreds = h('access-control-allow-credentials')?.toLowerCase() == 'true';
    if (cors != null) {
      final risky = cors.trim() == '*';
      out.add(SecurityHeaderFinding(
        name: 'CORS Allow-Origin',
        value: '$cors${corsCreds ? " (credentials: true)" : ""}',
        severity: (risky && corsCreds)
            ? AuditSeverity.critical
            : (risky ? AuditSeverity.info : AuditSeverity.ok),
        detail: risky
            ? 'Access-Control-Allow-Origin: * expuesto${corsCreds ? " CON credenciales" : ""}.'
            : 'CORS restringido a: $cors',
      ));
    }

    for (final opt in ['referrer-policy', 'permissions-policy']) {
      final val = h(opt);
      out.add(SecurityHeaderFinding(
        name: opt,
        value: val ?? 'ausente',
        severity: val == null ? AuditSeverity.info : AuditSeverity.ok,
        detail: val ?? 'Cabecera opcional no configurada.',
      ));
    }

    final server = h('server') ?? h('x-powered-by');
    if (server != null && server.isNotEmpty) {
      out.add(SecurityHeaderFinding(
        name: 'Fingerprint Servidor',
        value: server,
        severity: AuditSeverity.info,
        detail: 'Expone tecnología en cabecera: $server',
      ));
    }
    return out;
  }

  /// Revisa banderas reales `HttpOnly`, `Secure` y `SameSite` en las cookies del WebView.
  static List<String> auditCookies(List<BrowserCookieEntry> cookies, {required String scheme}) {
    final warnings = <String>[];
    for (final c in cookies) {
      final flags = <String>[
        if (!c.isHttpOnly) 'sin HttpOnly',
        if (scheme == 'https' && !c.isSecure) 'sin Secure',
        if (c.sameSite.isEmpty) 'sin SameSite',
      ];
      if (flags.isNotEmpty) {
        warnings.add('${c.name}: ${flags.join(", ")}');
      }
    }
    return warnings;
  }
}
