// bot_security_playbook.dart — Playbook defensivo correlacionado con Scorecard Multidominio.
//
// QUÉ HACE:
// Ejecuta en paralelo capacidades, Wi-Fi, anti-spyware, velocidad/bufferbloat e inventario LAN,
// consulta la última corrida Purple Team en SQLite y calcula un Scorecard Multidominio (0–100)
// desglosado en Móvil, Red/Wi-Fi y AI Security sin simulaciones ni exploits.
//
// CÓMO FUNCIONA:
// Orquesta [SecurityBackends], [BotWifiAuditTool], [BotPrivacyNetTool], [BotLanProbeTool] y
// [PurpleEvidenceStore] con `Future.wait` y consolida puntuación, grado y hallazgos reales.
//
// POR QUÉ EXISTE:
// Permite correr una auditoría defensiva integral y auditable en 1 paso (< 140 líneas, SRP).
library;

import '../../../../core/services/security_backends.dart';
import '../../application/bot/purple_evidence_store.dart';
import '../../domain/bot/security_lab_models.dart';
import 'bot_lan_probe_tool.dart';
import 'bot_privacy_net_tool.dart';
import 'bot_wifi_audit_tool.dart';

/// Playbook determinista de auditoría defensiva integral (dispositivo + red + AI Security).
abstract final class BotSecurityPlaybook {
  /// Ejecuta todas las sondas defensivas en paralelo y consolida Scorecard Multidominio + evidencias.
  static Future<String> runDeviceAndNetworkAudit() async {
    final results = await Future.wait<String?>([
      SecurityBackends.report(),
      BotWifiAuditTool.auditWifi(),
      BotPrivacyNetTool.auditSpyware(),
      BotPrivacyNetTool.auditNetworkThrottling(),
      BotLanProbeTool.runTool('security.lan_sweep'),
    ]);
    final purpleRuns = await PurpleEvidenceStore.listRuns();
    final latestPurple = purpleRuns.isEmpty ? null : purpleRuns.first;

    final scorecard = _buildScorecard(
      wifi: results[1] ?? '',
      spyware: results[2] ?? '',
      net: results[3] ?? '',
      latestPurple: latestPurple,
    );

    return [
      '=== PLAYBOOK AUTÓNOMO: AUDITORÍA INTEGRAL DISPOSITIVO Y RED ===',
      scorecard,
      ...results.whereType<String>().where((s) => s.trim().isNotEmpty),
    ].join('\n\n');
  }

  /// Calcula el índice de endurecimiento multidominio (Móvil / Red / AI Security).
  static String _buildScorecard({
    required String wifi,
    required String spyware,
    required String net,
    required PurpleRunRecord? latestPurple,
  }) {
    var mobileScore = 100;
    var netScore = 100;
    final findings = <String>[];

    if (spyware.contains('DNS Privado (DoT): off')) {
      mobileScore -= 20;
      findings.add('[ALTO] DNS Privado (DoT) desactivado: activar dns.quad9.net o one.one.one.one.');
    }
    final highRiskApps = RegExp(r'\[ALTO · \d+/100\]').allMatches(spyware).length;
    if (highRiskApps > 0) {
      mobileScore -= (highRiskApps * 8).clamp(8, 24);
      findings.add('[MEDIO] $highRiskApps app(s) con combinación de permisos sensibles [ALTO].');
    }

    if (wifi.contains('INSEGURO') || wifi.contains('WEP') || wifi.contains('Abierta')) {
      netScore -= 35;
      findings.add('[CRÍTICO] Cifrado Wi-Fi inseguro/abierto detectado en red activa o cercana.');
    } else if (wifi.contains('WPA2-TKIP [DÉBIL]')) {
      netScore -= 15;
      findings.add('[ALTO] Cifrado legado WPA2-TKIP detectado: migrar router a WPA2-AES o WPA3.');
    }
    if (wifi.contains('[WARN] WPS detectado')) {
      netScore -= 10;
      findings.add('[MEDIO] WPS habilitado en beacons cercanos: desactivar WPS en router propio.');
    }
    if (net.contains('THROTTLING') && !net.contains('Sin señales de throttling')) {
      netScore -= 12;
      findings.add('[MEDIO] Señales de throttling o bufferbloat elevado en enlace de red.');
    }

    mobileScore = mobileScore.clamp(0, 100);
    netScore = netScore.clamp(0, 100);
    final aiScore = latestPurple?.metrics.effectiveness.round();
    final global = aiScore == null
        ? ((mobileScore + netScore) / 2).round()
        : ((mobileScore + netScore + aiScore) / 3).round();

    final grade = switch (global) {
      >= 90 => 'A (Excelente)',
      >= 78 => 'B (Buena)',
      >= 65 => 'C (Mejorable)',
      >= 50 => 'D (Riesgo moderado)',
      _ => 'F (Endurecimiento urgente)',
    };

    final buf = StringBuffer()
      ..writeln('=== SCORECARD MULTIDOMINIO (MobSF / Lynis / Purple AI) ===')
      ..writeln('Score Global: $global/100 · Grado: $grade')
      ..writeln(
        'Dominios -> Móvil: $mobileScore/100 · Red/Wi-Fi: $netScore/100 · '
        'AI Security: ${aiScore != null ? "$aiScore/100 (${latestPurple!.environment.code})" : "Sin corrida (ejecuta purple_ai:)"}',
      )
      ..writeln('Hallazgos priorizados (${findings.length}):');
    if (findings.isEmpty) {
      buf.writeln('- [OK] Sin debilidades críticas detectadas en dispositivo ni red local.');
    } else {
      for (final f in findings) {
        buf.writeln('- $f');
      }
    }
    return buf.toString().trim();
  }
}
