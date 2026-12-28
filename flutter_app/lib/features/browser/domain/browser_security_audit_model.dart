// browser_security_audit_model.dart — Modelos de auditoría real de seguridad Web y Red.
// QUÉ HACE: Modela hallazgos verificados de cabeceras HTTP (HSTS, CSP, XFO, XCTO, CORS),
//   certificados TLS X.509 reales, puertos TCP abiertos, cookies inseguras e higiene del DOM.
// CÓMO FUNCIONA: Estructuras inmutables rellenadas únicamente por mediciones reales de red/DOM
//   y formateables como resumen estructurado tanto para la UI DevTools como para el agente.
// POR QUÉ EXISTE: Separa el dominio de auditoría de seguridad en < 199 líneas (SRP/SOLID).
library;

import '../../../../core/services/network_capability_manager.dart';

/// Nivel de severidad de un hallazgo de auditoría de red o seguridad web.
enum AuditSeverity { ok, info, warn, critical }

/// Resultado individual al inspeccionar una cabecera de seguridad HTTP real o política CORS.
class SecurityHeaderFinding {
  const SecurityHeaderFinding({
    required this.name,
    required this.value,
    required this.severity,
    required this.detail,
  });

  final String name;
  final String value;
  final AuditSeverity severity;
  final String detail;
}

/// Información real del certificado X.509 negociado mediante `SecureSocket` TLS.
class TlsCertificateInfo {
  const TlsCertificateInfo({
    required this.verified,
    this.subject = '',
    this.issuer = '',
    this.validFrom,
    this.validTo,
    this.daysRemaining,
    this.sha1Hex = '',
    this.error,
  });

  final bool verified;
  final String subject;
  final String issuer;
  final DateTime? validFrom;
  final DateTime? validTo;
  final int? daysRemaining;
  final String sha1Hex;
  final String? error;
}

/// Diagnóstico pasivo del DOM renderizado en busca de contenido mixto, forms HTTP y hooks.
class DomSecurityHygiene {
  const DomSecurityHygiene({
    this.mixedContentCount = 0,
    this.insecureFormCount = 0,
    this.inlineScriptCount = 0,
    this.fingerprintingSignals = const [],
  });

  final int mixedContentCount;
  final int insecureFormCount;
  final int inlineScriptCount;
  final List<String> fingerprintingSignals;
}

/// Informe consolidado de auditoría defensiva en tiempo real para una URL activa.
class BrowserSecurityAuditReport {
  const BrowserSecurityAuditReport({
    required this.targetUrl,
    required this.host,
    required this.scheme,
    required this.auditedAt,
    this.blockedByFirewall = false,
    this.firewallReason,
    this.statusCode = 0,
    this.resolvedIps = const [],
    this.headerFindings = const [],
    this.tlsInfo,
    this.tcpPorts = const [],
    this.cookieWarnings = const [],
    this.domHygiene,
  });

  final String targetUrl;
  final String host;
  final String scheme;
  final DateTime auditedAt;
  final bool blockedByFirewall;
  final String? firewallReason;
  final int statusCode;
  final List<String> resolvedIps;
  final List<SecurityHeaderFinding> headerFindings;
  final TlsCertificateInfo? tlsInfo;
  final List<TcpPortProbeResult> tcpPorts;
  final List<String> cookieWarnings;
  final DomSecurityHygiene? domHygiene;

  /// Cuenta hallazgos críticos o de advertencia para mostrar badge en UI.
  int get issueCount =>
      headerFindings
          .where((h) => h.severity == AuditSeverity.warn || h.severity == AuditSeverity.critical)
          .length +
      cookieWarnings.length +
      (domHygiene?.mixedContentCount ?? 0) +
      (domHygiene?.insecureFormCount ?? 0);

  /// Formatea el informe completo en texto estructurado para el agente o portapapeles.
  String toSummaryReport() {
    if (blockedByFirewall) {
      return '[browser.audit_security:blocked] Destino bloqueado por firewall SSRF ($targetUrl): $firewallReason';
    }
    final b = StringBuffer()
      ..writeln('AUDITORÍA REAL DE RED Y SEGURIDAD: $targetUrl')
      ..writeln('Host: $host · HTTP $statusCode · DNS: ${resolvedIps.isEmpty ? "sin resolución" : resolvedIps.join(", ")}');
    if (tlsInfo != null) {
      final tls = tlsInfo!;
      b.writeln(
        tls.verified
            ? 'TLS: OK · Emisor: ${tls.issuer} · Expira en ${tls.daysRemaining ?? "?"} días · SHA1: ${tls.sha1Hex}'
            : 'TLS: ALERTA (${tls.error ?? "no disponible"})',
      );
    }
    final openPorts = tcpPorts
        .where((p) => p.open)
        .map((p) => '${p.port}(${p.elapsedMs}ms${p.banner.isNotEmpty ? " · ${p.banner}" : ""})')
        .toList();
    b.writeln('Puertos TCP abiertos (${tcpPorts.length} sondeados): ${openPorts.isEmpty ? "ninguno" : openPorts.join(", ")}');
    b.writeln('Cabeceras de seguridad:');
    for (final h in headerFindings) {
      b.writeln('  - [${h.severity.name.toUpperCase()}] ${h.name}: ${h.detail}');
    }
    if (cookieWarnings.isNotEmpty) {
      b.writeln('Cookies con banderas faltantes (${cookieWarnings.length}):');
      for (final c in cookieWarnings.take(8)) {
        b.writeln('  - $c');
      }
    }
    if (domHygiene != null) {
      b.writeln(
        'DOM pasivo: mixedContent=${domHygiene!.mixedContentCount}, '
        'httpForms=${domHygiene!.insecureFormCount}, inlineScripts=${domHygiene!.inlineScriptCount}, '
        'signals=${domHygiene!.fingerprintingSignals.join(",")}',
      );
    }
    return b.toString().trimRight();
  }
}
