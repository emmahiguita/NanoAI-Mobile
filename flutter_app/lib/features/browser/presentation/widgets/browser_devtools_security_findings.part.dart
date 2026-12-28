// browser_devtools_security_findings.part.dart — Hallazgos reales HTTP, TLS, TCP y DOM.
// QUÉ HACE: Renderiza la tarjeta resumen (DNS, TLS X.509, puertos TCP abiertos y DOM pasivo)
//   junto con la lista de cabeceras de seguridad y advertencias reales de cookies.
// CÓMO FUNCIONA: Extiende [_BrowserDevToolsSecurityViewState] usando un flujo limpio y
//   colores semánticos Material 3 según la severidad real medida.
// POR QUÉ EXISTE: Separa los hallazgos Web/Red de la vista Kali manteniendo `< 199` líneas.

part of 'browser_devtools_security_view.dart';

extension _BrowserDevToolsSecurityFindings on _BrowserDevToolsSecurityViewState {
  Color _severityColor(AuditSeverity s, ColorScheme scheme) {
    final dark = scheme.brightness == Brightness.dark;
    return switch (s) {
      AuditSeverity.critical => scheme.error,
      AuditSeverity.warn => dark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
      AuditSeverity.ok => dark ? const Color(0xFF34D399) : const Color(0xFF047857),
      AuditSeverity.info => scheme.primary,
    };
  }

  /// Construye la columna de resultados HTTP, TLS, puertos TCP, cookies e higiene DOM.
  Widget _buildAuditFindingsColumn(ColorScheme scheme) {
    final rep = _report;
    if (_auditing && rep == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (rep == null) {
      return Center(
        child: Text(
          'Abre una URL http/https para auditar TLS, puertos y cabeceras.',
          style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: scheme.onSurfaceVariant),
        ),
      );
    }
    if (rep.blockedByFirewall) {
      return Text(
        rep.firewallReason ?? 'Bloqueado por firewall SSRF.',
        style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: scheme.error),
      );
    }

    final openPorts = rep.tcpPorts.where((p) => p.open).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildAuditSummaryCard(scheme, rep, openPorts.length),
        const SizedBox(height: 8),
        for (final h in rep.headerFindings)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.circle, size: 8, color: _severityColor(h.severity, scheme)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${h.name}: ${h.detail}',
                    style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10.5, color: scheme.onSurface),
                  ),
                ),
              ],
            ),
          ),
        if (rep.cookieWarnings.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Cookies (${rep.cookieWarnings.length}): ${rep.cookieWarnings.take(4).join(" · ")}',
            style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, color: _severityColor(AuditSeverity.warn, scheme)),
          ),
        ],
      ],
    );
  }

  /// Tarjeta resumen con DNS, vigencia TLS X.509, puertos TCP reales y DOM pasivo.
  Widget _buildAuditSummaryCard(
    ColorScheme scheme,
    BrowserSecurityAuditReport rep,
    int openPortCount,
  ) {
    final tls = rep.tlsInfo;
    final dom = rep.domHygiene;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant, width: 0.7),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${rep.host} · HTTP ${rep.statusCode} · DNS: ${rep.resolvedIps.join(", ")}',
            style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10.5, fontWeight: FontWeight.w600, color: scheme.onSurface),
          ),
          if (tls != null)
            Text(
              tls.verified ? 'TLS OK (${tls.daysRemaining}d) · ${tls.issuer}' : 'TLS ALERTA: ${tls.error}',
              style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, color: tls.verified ? _severityColor(AuditSeverity.ok, scheme) : scheme.error),
            ),
          Text(
            'Puertos TCP abiertos ($openPortCount/${rep.tcpPorts.length}): '
            '${rep.tcpPorts.where((p) => p.open).map((p) => "${p.port}(${p.elapsedMs}ms${p.banner.isNotEmpty ? " · ${p.banner}" : ""})").join(", ")}',
            style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, color: scheme.onSurfaceVariant),
          ),
          if (dom != null)
            Text(
              'DOM: mixed=${dom.mixedContentCount} · httpForms=${dom.insecureFormCount} · ${dom.fingerprintingSignals.join("/")}',
              style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, color: scheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}
