// bot_privacy_net_tool.dart — Auditor real Anti-Spyware, Privacidad DNS y Throttling/Bufferbloat.
// QUÉ HACE: (1) Invoca el canal nativo `privacy_net_audit` para detectar servicios de accesibilidad,
//   Device Admins, apps con permisos tipo spyware/sideload y estado real de DNS Privado y Wi-Fi;
//   (2) Mide velocidad real (Mbps), latencia, jitter y Bufferbloat para detectar retención o
//   saturación de red por ISP o dispositivos acaparando ancho de banda.
// CÓMO FUNCIONA: Usa MethodChannel + dart:io Socket/HttpClient con timeouts acotados y cierre
//   determinista en `finally` (cero simulaciones, cero root, < 199 líneas).
// POR QUÉ EXISTE: Da al dueño diagnóstico forense real contra spyware y saturación de su red.
library;

import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';

part 'bot_network_throttling_probe.part.dart';

/// Herramientas defensivas reales de Anti-Spyware y diagnóstico de Throttling/Bufferbloat.
abstract final class BotPrivacyNetTool {
  static const MethodChannel _ch = MethodChannel('dev.nanoai.mobile/privacy_net_audit');

  /// Ejecuta auditoría real Anti-Spyware y Privacidad sobre el dispositivo Android actual.
  static Future<String> auditSpyware() async {
    if (!Platform.isAndroid) {
      return '[spyware] La auditoría nativa de permisos Android solo aplica en dispositivo móvil.';
    }
    try {
      final raw = await _ch.invokeMethod<dynamic>('auditPrivacyAndNet');
      if (raw is! Map) return '[spyware] El canal nativo no devolvió datos válidos.';
      final a11y = (raw['accessibilityServices'] as List?) ?? const [];
      final admins = (raw['deviceAdmins'] as List?) ?? const [];
      final dnsMode = raw['privateDnsMode']?.toString() ?? 'desconocido';
      final dnsHost = raw['privateDnsHost']?.toString() ?? '';
      final vpn = raw['vpnActive'] == true;
      final wifiIp = raw['wifiIpv4']?.toString() ?? '';
      final wifiGw = raw['wifiGateway']?.toString() ?? '';
      final wifiDns = ((raw['wifiDns'] as List?) ?? const []).join(', ');
      final rxMb = raw['totalRxMb'] ?? 0;
      final txMb = raw['totalTxMb'] ?? 0;
      final scanned = raw['scannedUserApps'] ?? 0;
      final sideload = raw['sideloadedApps'] ?? 0;
      final risky = (raw['riskyApps'] as List?) ?? const [];

      final buf = StringBuffer()
        ..writeln('=== AUDITORÍA REAL ANTI-SPYWARE Y PRIVACIDAD (Android sin root) ===')
        ..writeln('Apps de usuario analizadas: $scanned · Sideload/externas: $sideload')
        ..writeln('Servicios de Accesibilidad activos (${a11y.length}): '
            '${a11y.isEmpty ? "Ninguno [OK]" : a11y.join(" | ")}')
        ..writeln('Administradores de dispositivo (${admins.length}): '
            '${admins.isEmpty ? "Ninguno [OK]" : admins.join(" | ")}')
        ..writeln('DNS Privado (DoT): $dnsMode${dnsHost.isNotEmpty ? " ($dnsHost)" : ""}'
            '${dnsMode != "hostname" ? " [RIESGO: ISP puede ver/filtrar DNS]" : " [OK]"}')
        ..writeln('VPN activa: ${vpn ? "Sí" : "No"} · Wi-Fi real: ${wifiIp.isEmpty ? "N/A" : wifiIp}'
            ' · Gateway real: ${wifiGw.isEmpty ? "N/A" : wifiGw}')
        ..writeln('DNS del router Wi-Fi: ${wifiDns.isEmpty ? "N/A" : wifiDns}')
        ..writeln('Tráfico acumulado desde arranque: ↓ $rxMb MB / ↑ $txMb MB')
        ..writeln()
        ..writeln('=== APPS CON PERMISOS SENSIBLES OTORGADOS (${risky.length} detectadas) ===');

      if (risky.isEmpty) {
        buf.writeln('Sin combinaciones críticas de permisos spyware otorgados.');
      } else {
        for (final item in risky) {
          if (item is! Map) continue;
          final score = item['score'] ?? 0;
          final sev = (score is num && score >= 65) ? 'ALTO' : 'MEDIO';
          final perms = ((item['grantedPerms'] as List?) ?? const []).join(', ');
          buf.writeln(
            '- [$sev · $score/100] ${item['name']} (${item['package']})\n'
            '  Origen: ${item['installer']} · Permisos: $perms',
          );
        }
      }

      buf
        ..writeln()
        ..writeln('=== ACCIONES RECOMENDADAS ===');
      if (dnsMode != 'hostname') {
        buf.writeln('- Activa DNS Privado en Ajustes > Red > DNS Privado: dns.quad9.net o one.one.one.one');
      }
      if (a11y.isNotEmpty) {
        buf.writeln('- Revisa Accesibilidad: desactiva cualquier servicio que no reconozcas.');
      }
      if (risky.isNotEmpty) {
        buf.writeln('- Revoca micrófono/ubicación en segundo plano/SMS a apps no esenciales.');
      }
      return buf.toString().trim();
    } on PlatformException catch (e) {
      return '[spyware] Error nativo: ${e.message ?? e.code}';
    } catch (e) {
      return '[spyware] Error inesperado: $e';
    }
  }

  /// Mide latencia DNS, jitter TCP, velocidad real (Mbps) y Bufferbloat para detectar retención.
  static Future<String> auditNetworkThrottling() => _runNetworkThrottlingAudit();
}
