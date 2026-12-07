// bot_security_drift.dart — Detector de regresiones (Security Drift), TLS 1.0–1.3 y Capability Probe.
// QUÉ HACE: Compara la auditoría actual contra el Ledger SHA-256, genera chequeo preciso de
//   protocolos TLS 1.0–1.3 y ejecuta un Capability Probe real del entorno Android/Alpine.
// CÓMO FUNCIONA: Filtra falsos positivos `Cipher is (NONE)` de OpenSSL y verifica en disco los
//   binarios reales instalados en Alpine sin asumir soporte GPU/OpenCL no verificado.
// POR QUÉ EXISTE: Garantiza diagnósticos honestos, reproducibles y monitoreo de regresiones (< 130L).
library;

import 'dart:convert';
import 'dart:io';
import '../../../../core/services/terminal_dependencies.dart';
import '../../application/bot/bot_security_scope_store.dart';

/// Utilidades de detección de regresiones, pruebas TLS multi-versión y Capability Probe.
abstract final class BotSecurityDrift {
  static const _gradeRank = {'A+': 6, 'A': 5, 'B': 4, 'C': 3, 'D': 2, 'F': 1};

  /// Construye un rastreo OSINT 100% pasivo en Alpine (IPs DNS, WHOIS/ASN/País y emisor TLS).
  static String buildOsintOriginCommand(String host) =>
      'alpine: echo "=== RASTREO DE ORIGEN OSINT PASIVO ($host) ===" && '
      'echo "IPs (A/AAAA):" && dig +short A "$host" && dig +short AAAA "$host" && '
      'echo "=== WHOIS / PROVEEDOR / PAÍS ===" && '
      '(whois "$host" 2>/dev/null | grep -iE "Registrar:|OrgName:|Organization:|Country:|NetName:|Creation Date:|Name Server:" | head -n 16 || echo "Sin respuesta WHOIS") && '
      'echo "=== CERTIFICADO TLS EMISOR ===" && '
      '(echo | openssl s_client -connect "$host:443" -servername "$host" 2>/dev/null | openssl x509 -noout -subject -issuer -dates || echo "Sin TLS en 443")';

  /// Construye una auditoría autorizada del router/gateway de la propia red Wi-Fi/LAN del usuario.
  /// Detecta la puerta de enlace activa con `ip route` (o usa la IP LAN dada) y sondea puertos riesgosos.
  static String buildOwnLanAuditCommand([String? explicitIp]) {
    final targetExpr = (explicitIp != null && explicitIp.trim().isNotEmpty)
        ? explicitIp.trim()
        : r'$(ip route 2>/dev/null | awk "/default/ {print \$3; exit}")';
    return 'alpine: gw="$targetExpr"; '
        '[ -z "\$gw" ] && gw="192.168.1.1"; '
        'echo "=== AUDITORÍA DE TU RED LAN / ROUTER (\$gw) ===" && '
        'echo "Interfaz local:" && ip -4 addr show 2>/dev/null | grep "inet " | head -n 4 && '
        'echo "=== PUERTOS TCP EN TU ROUTER (\$gw) ===" && '
        'nmap -sT -Pn --host-timeout 15s -p 21,22,23,53,80,443,445,3306,5432,8080,8443 "\$gw" && '
        'echo "=== CABECERA PANEL HTTP (\$gw:80) ===" && '
        '(curl -sSI --max-time 4 "http://\$gw" | head -n 8 || echo "Sin panel HTTP en puerto 80")';
  }

  /// Construye un script Alpine ARM64 de auditoría profunda defensiva (TLS + DNS/SPF/DMARC/CAA + HTTP).
  static String buildDeepAlpineAuditCommand(String host, String url) =>
      'alpine: echo "=== 1. HEADERS & CORS ($url) ===" && '
      'curl -sSI --max-time 8 "$url" | head -n 20 && '
      'echo "=== 2. TLS CERTIFICADO ($host:443) ===" && '
      'echo | openssl s_client -connect "$host:443" -servername "$host" 2>/dev/null '
      '| openssl x509 -noout -subject -issuer -dates && '
      'echo "=== 3. DNS POSTURA (SPF / DMARC / CAA / MX) ===" && '
      'echo "SPF/TXT:" && dig +short TXT "$host" && '
      'echo "DMARC:" && dig +short TXT "_dmarc.$host" && '
      'echo "CAA:" && dig +short CAA "$host" && '
      'echo "MX:" && dig +short MX "$host"';

  /// Construye un chequeo real de protocolos TLS (1.0, 1.1, 1.2, 1.3) usando OpenSSL en Alpine.
  /// Filtra `Cipher is (NONE)` y `Cipher is 0000` para reportar rechazos legados con precisión.
  static String buildTlsProtocolAuditCommand(String host) =>
      'alpine: echo "=== AUDITORÍA PROTOCOLOS TLS ($host:443) ===" && '
      'for p in tls1 tls1_1 tls1_2 tls1_3; do '
      'out=\$(echo | openssl s_client -connect "$host:443" -servername "$host" -\$p 2>&1); '
      'if echo "\$out" | grep -q "Cipher is " && '
      '! echo "\$out" | grep -qE "Cipher is \\(NONE\\)|Cipher is 0000"; then '
      'cipher=\$(echo "\$out" | grep -E "Protocol|Cipher" | head -n 2 | tr "\\n" " "); '
      'echo "[\$p] ACEPTADO · \$cipher"; else echo "[\$p] RECHAZADO (seguro si es legado)"; fi; done';

  /// Ejecuta un Capability Probe honesto del dispositivo y subsistemas de seguridad reales.
  static Future<String> runCapabilityProbe() async {
    final deps = TerminalDependencies.instance;
    if (deps.alpine == null) await deps.initAll();
    final alpine = deps.alpine;
    final alpineInstalled = alpine != null && await alpine.isInstalled();
    final rootfs = alpineInstalled ? (await alpine.start()).rootfsPath : '';

    String binStatus(String rel) =>
        alpineInstalled && (File('$rootfs$rel').existsSync() || Link('$rootfs$rel').existsSync())
            ? 'AVAILABLE'
            : 'UNAVAILABLE';

    final report = {
      'schemaVersion': '1.0',
      'operation': 'security.capability_probe',
      'timestamp': DateTime.now().toIso8601String(),
      'platform': {
        'os': Platform.operatingSystem,
        'osVersion': Platform.operatingSystemVersion,
        'processors': Platform.numberOfProcessors,
      },
      'capabilities': {
        'webAuditNative': 'AVAILABLE',
        'safFilePicker': 'AVAILABLE',
        'apkForensicsNative': 'AVAILABLE',
        'secretScannerOffline': 'AVAILABLE',
        'pdfCanonicalReport': 'AVAILABLE',
        'alpineProotRootfs': alpineInstalled ? 'AVAILABLE' : 'UNAVAILABLE',
        'alpineCurl': binStatus('/usr/bin/curl'),
        'alpineOpenssl': binStatus('/usr/bin/openssl'),
        'alpineDig': binStatus('/usr/bin/dig'),
        'alpineNmap': binStatus('/usr/bin/nmap'),
        'openclGpuBackend': 'UNVERIFIED',
      },
    };
    return const JsonEncoder.withIndent('  ').convert(report);
  }

  /// Clasifica el hallazgo por capa técnica (protocolo/configuración, credenciales, cripto o estático).
  static String classifyLayer(String rawOutput) {
    final lower = rawOutput.toLowerCase();
    if (lower.contains('tls') || lower.contains('dns') || lower.contains('puerto')) {
      return 'protocol_and_configuration';
    }
    if (lower.contains('secret') || lower.contains('clave')) return 'credentials_and_secrets';
    if (lower.contains('criptográfico')) return 'cryptography_and_pqc';
    return 'implementation_and_static';
  }

  /// Compara la auditoría actual contra el último registro del mismo objetivo en el Ledger.
  static String? summarizeDrift({
    required String target,
    required String newGrade,
    required String newSha256,
    required List<SecurityEvidenceEntry> previousEntries,
  }) {
    if (target == 'local') return null;
    final prev = previousEntries.where((e) => e.target == target).firstOrNull;
    if (prev == null) {
      return '🔄 Security Drift: primera línea base registrada para "$target" (Nota $newGrade).';
    }
    if (prev.sha256Hex == newSha256) {
      return '🔄 Security Drift: sin cambios respecto a la auditoría previa ($target · Nota $newGrade).';
    }
    final oldRank = _gradeRank[prev.grade] ?? 0;
    final newRank = _gradeRank[newGrade] ?? 0;
    if (newRank < oldRank) {
      return '⚠️ SECURITY DRIFT (REGRESIÓN): $target bajó de Nota ${prev.grade} → $newGrade '
          '(evidencia cambió desde ${prev.timestampIso.substring(0, 16)}).';
    }
    if (newRank > oldRank) {
      return '✅ Security Drift (MEJORA): $target subió de Nota ${prev.grade} → $newGrade.';
    }
    return '🔄 Security Drift: cambió la evidencia de $target (Nota estable en $newGrade).';
  }
}
