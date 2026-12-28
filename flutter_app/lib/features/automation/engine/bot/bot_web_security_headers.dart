// bot_web_security_headers.dart — Auditor pasivo de postura HTTP, CSP, HSTS, CORS y Cookies.
//
// QUÉ HACE:
// Evalúa de forma 100% pasiva las cabeceras de respuesta HTTP y atributos de cookies de un
// dominio autorizado (`HSTS`, `CSP`, `X-Frame-Options`, `X-Content-Type-Options`,
// `Referrer-Policy`, `Permissions-Policy`, `CORS`, `Secure`/`HttpOnly`/`SameSite` y fuga de banners).
//
// CÓMO FUNCIONA:
// Inspecciona `HttpClientResponse.headers` y `HttpClientResponse.cookies`, descuenta puntos
// según severidad OWASP Secure Headers Project y calcula un Score 0–100 (Grado A+..F).
//
// POR QUÉ EXISTE:
// Aporta auditoría defensiva web de nivel profesional manteniendo `bot_web_bug_nav_tool.dart` < 199L.
library;

import 'dart:io';

/// Evaluador pasivo de cabeceras de seguridad HTTP y endurecimiento de cookies (OWASP).
abstract final class BotWebSecurityHeaders {
  /// Analiza [res] para [uri] y devuelve el bloque estructurado con score y recomendaciones.
  static String assess(HttpClientResponse res, Uri uri) {
    final h = res.headers;
    var score = 100;
    final findings = <String>[];

    final hsts = h.value('strict-transport-security') ?? '';
    final csp = h.value('content-security-policy') ?? '';
    final xfo = h.value('x-frame-options') ?? '';
    final xcto = h.value('x-content-type-options') ?? '';
    final refPol = h.value('referrer-policy') ?? '';
    final permPol = h.value('permissions-policy') ?? '';
    final acao = h.value('access-control-allow-origin') ?? '';
    final acac = h.value('access-control-allow-credentials') ?? '';
    final server = h.value('server') ?? '';
    final powered = h.value('x-powered-by') ?? '';

    if (uri.scheme != 'https') {
      score -= 30;
      findings.add('[CRÍTICO] Sitio servido sin HTTPS: habilitar TLS 1.2/1.3 y redirección 301.');
    } else if (hsts.isEmpty) {
      score -= 15;
      findings.add('[ALTO] Falta Strict-Transport-Security (HSTS).');
    }

    if (csp.isEmpty) {
      score -= 18;
      findings.add('[ALTO] Falta Content-Security-Policy (CSP) contra inyección de scripts.');
    } else if (csp.contains("'unsafe-inline'") || csp.contains("'unsafe-eval'")) {
      score -= 8;
      findings.add('[MEDIO] CSP contiene unsafe-inline/unsafe-eval: migrar a nonces o hashes.');
    }

    if (xfo.isEmpty && !csp.toLowerCase().contains('frame-ancestors')) {
      score -= 10;
      findings.add('[MEDIO] Falta X-Frame-Options o CSP frame-ancestors (clickjacking).');
    }
    if (xcto.toLowerCase() != 'nosniff') {
      score -= 8;
      findings.add('[MEDIO] Falta X-Content-Type-Options: nosniff.');
    }
    if (refPol.isEmpty) {
      score -= 5;
      findings.add('[INFO] Falta Referrer-Policy (recomendado: strict-origin-when-cross-origin).');
    }
    if (permPol.isEmpty) {
      score -= 4;
      findings.add('[INFO] Falta Permissions-Policy para restringir cámara/micrófono/ubicación.');
    }
    if (acao.trim() == '*' && acac.toLowerCase() == 'true') {
      score -= 15;
      findings.add('[ALTO] CORS permisivo: Access-Control-Allow-Origin: * con credenciales.');
    }
    if (powered.isNotEmpty || RegExp(r'\d+\.\d+').hasMatch(server)) {
      score -= 4;
      findings.add('[INFO] Fuga de versión en cabeceras (${[server, powered].where((s) => s.isNotEmpty).join(" / ")}).');
    }

    final rawCookies = h[HttpHeaders.setCookieHeader] ?? const <String>[];
    var weakCookies = 0;
    for (final c in rawCookies) {
      final low = c.toLowerCase();
      if (!low.contains('httponly') || (uri.scheme == 'https' && !low.contains('secure')) || !low.contains('samesite')) {
        weakCookies++;
      }
    }
    if (weakCookies > 0) {
      score -= (weakCookies * 6).clamp(6, 15);
      findings.add('[MEDIO] $weakCookies cookie(s) sin banderas completas Secure/HttpOnly/SameSite.');
    }

    final clamped = score.clamp(0, 100);
    final grade = switch (clamped) {
      >= 95 => 'A+',
      >= 85 => 'A',
      >= 75 => 'B',
      >= 60 => 'C',
      >= 45 => 'D',
      _ => 'F',
    };

    final buf = StringBuffer()
      ..writeln('=== POSTURA DE SEGURIDAD HTTP / OWASP HEADERS ===')
      ..writeln('Score Web: $clamped/100 · Grado: $grade · Cookies evaluadas: ${rawCookies.length}');
    if (findings.isEmpty) {
      buf.writeln('[OK] Cabeceras defensivas y cookies endurecidas correctamente.');
    } else {
      for (final f in findings) {
        buf.writeln('- $f');
      }
    }
    return buf.toString().trim();
  }
}
