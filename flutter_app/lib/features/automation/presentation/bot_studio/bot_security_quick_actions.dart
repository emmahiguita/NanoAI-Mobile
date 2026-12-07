import 'package:flutter/material.dart';
import '../../engine/bot/bot_security_drift.dart';
import 'bot_quick_action.dart';

/// Construye acciones rápidas para las capacidades integradas del auditor.
abstract final class BotSecurityQuickActions {
  /// Prepara herramientas locales y objetivos web a partir del texto de Studio.
  static List<BotQuickAction> forTarget(String url, String host) => [
    const BotQuickAction(
      label: 'Consultar OSV',
      icon: Icons.policy_outlined,
      command: '__osv_lookup__',
    ),
    BotQuickAction(
      label: 'Auditar TLS/Web',
      icon: Icons.verified_user_rounded,
      command: 'audit_web: $url',
    ),
    const BotQuickAction(
      label: 'Anti-Spyware',
      icon: Icons.gpp_maybe_rounded,
      command: 'spyware:',
    ),
    const BotQuickAction(
      label: 'Velocidad / Red',
      icon: Icons.speed_rounded,
      command: 'red:',
    ),
    const BotQuickAction(
      label: 'Auditar Wi-Fi',
      icon: Icons.wifi_find_rounded,
      command: 'wifi:',
    ),
    BotQuickAction(
      label: 'Auditar mi LAN',
      icon: Icons.router_rounded,
      command: BotSecurityDrift.buildOwnLanAuditCommand(),
    ),
    BotQuickAction(
      label: 'Profunda (SPF/DMARC)',
      icon: Icons.radar_rounded,
      command: BotSecurityDrift.buildDeepAlpineAuditCommand(host, url),
    ),
    BotQuickAction(
      label: 'Rastrear Origen',
      icon: Icons.travel_explore_rounded,
      command: BotSecurityDrift.buildOsintOriginCommand(host),
    ),
    BotQuickAction(
      label: 'TLS 1.0–1.3',
      icon: Icons.lock_clock_rounded,
      command: BotSecurityDrift.buildTlsProtocolAuditCommand(host),
    ),
    const BotQuickAction(
      label: 'Crypto/PQC (SAF)',
      icon: Icons.enhanced_encryption_rounded,
      command: '__pick_crypto__',
    ),
    const BotQuickAction(
      label: 'Analizar PCAP (SAF)',
      icon: Icons.analytics_rounded,
      command: '__pick_pcap__',
    ),
    const BotQuickAction(
      label: 'Forense APK (SAF)',
      icon: Icons.android_rounded,
      command: '__pick_file__',
    ),
    const BotQuickAction(
      label: 'Secretos (SAF)',
      icon: Icons.manage_search_rounded,
      command: '__pick_dir__',
    ),
    const BotQuickAction(
      label: 'Generar Clave',
      icon: Icons.key_rounded,
      command: 'genclave:',
    ),
    const BotQuickAction(
      label: 'Diagnóstico',
      icon: Icons.fact_check_rounded,
      command: 'diagnostico:',
    ),
    const BotQuickAction(
      label: 'Kit Alpine',
      icon: Icons.download_for_offline_rounded,
      command:
          'alpine: apk add --no-cache curl openssl bind-tools whois nmap && '
          'curl --version | head -n 1 && openssl version && nmap --version | head -n 1',
    ),
  ];
}
