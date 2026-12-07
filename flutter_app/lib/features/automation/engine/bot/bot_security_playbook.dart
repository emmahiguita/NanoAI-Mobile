// bot_security_playbook.dart — Playbook defensivo correlacionado en una sola ejecución.
// QUÉ HACE: Ejecuta en paralelo capacidades, Wi-Fi, anti-spyware, velocidad/bufferbloat e
//   inventario LAN para entregar un diagnóstico integral del dispositivo y su red propia.
// CÓMO FUNCIONA: Orquesta [SecurityBackends], [BotWifiAuditTool], [BotPrivacyNetTool] y
//   [BotLanProbeTool] con `Future.wait` sin simulaciones ni privilegios ofensivos (< 55L).
// POR QUÉ EXISTE: Permite al bot y al usuario correr una auditoría correlacionada en 1 paso.
library;

import '../../../../core/services/security_backends.dart';
import 'bot_lan_probe_tool.dart';
import 'bot_privacy_net_tool.dart';
import 'bot_wifi_audit_tool.dart';

/// Playbook determinista de auditoría defensiva integral (dispositivo + red local).
abstract final class BotSecurityPlaybook {
  /// Ejecuta todas las sondas defensivas locales/red en paralelo y consolida el reporte.
  static Future<String> runDeviceAndNetworkAudit() async {
    final results = await Future.wait<String?>([
      SecurityBackends.report(),
      BotWifiAuditTool.auditWifi(),
      BotPrivacyNetTool.auditSpyware(),
      BotPrivacyNetTool.auditNetworkThrottling(),
      BotLanProbeTool.runTool('security.lan_sweep'),
    ]);

    return [
      '=== PLAYBOOK AUTÓNOMO: AUDITORÍA INTEGRAL DISPOSITIVO Y RED ===',
      ...results.whereType<String>().where((s) => s.trim().isNotEmpty),
    ].join('\n\n');
  }
}
