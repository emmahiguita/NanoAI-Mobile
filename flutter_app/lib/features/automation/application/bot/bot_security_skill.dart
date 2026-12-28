import 'package:flutter/material.dart';
import '../../domain/bot/bot_skill.dart';

/// Skill tipada que publica al planificador las herramientas locales de seguridad.
const nanoSecuritySkill = BotSkill(
  id: 'skill_security',
  name: 'Auditoría defensiva local',
  category: 'Seguridad',
  description:
      'Auditoría autorizada de web, Wi-Fi/LAN, PCAP, APK, secretos, criptografía y privacidad del dispositivo.',
  icon: Icons.shield_outlined,
  toolNames: [
    'security.wifi_audit',
    'security.web_bug_nav_audit',
    'security.spyware_audit',
    'security.network_throttling',
    'security.capability_probe',
    'security.secret_generator',
    'security.apk_forensics',
    'security.secret_scanner',
    'security.crypto_inventory',
    'security.pcap_forensics',
    'security.pcapdroid_start',
    'security.pcapdroid_stop',
    'security.pcapdroid_status',
    'security.pcapdroid_open',
    'security.netstats_uid',
    'security.lan_neighbors',
    'security.wifi_shell_scan',
    'security.ssdp_discovery',
    'security.mdns_discovery',
    'security.lan_sweep',
    'security.capability_matrix',
    'security.full_defensive_audit',
    'security.purple_ai_eval',
  ],
  requiresPrivilege: true,
);
