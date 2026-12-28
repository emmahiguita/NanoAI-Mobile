// bot_wifi_audit_tool.dart — Inspector pasivo de Wi-Fi nativo y analizador binario de PCAP.
// QUÉ HACE: Invoca el canal nativo `WifiAuditChannelHandler` para auditar la conexión Wi-Fi y
//   redes cercanas (WPA3/WPA2/WEP/Abierta, canales, señal), y analiza archivos `.pcap` propios.
// CÓMO FUNCIONA: Lee el mapa estructurado de Android por MethodChannel y parsea cabeceras
//   binarias PCAP (libpcap classic little/big endian) en Dart puro sin root ni dependencias extra.
// POR QUÉ EXISTE: Cubre auditoría inalámbrica pasiva y forense de capturas PCAPdroid (< 170L).
library;

import 'dart:io';
import 'package:flutter/services.dart';

import '../../../../core/services/pcap_deep_analyzer.dart';
import '../../../../core/services/runtime_channels.dart';
import '../../../../core/services/wifi_channel_analyzer.dart';
import '../../../../core/services/wifi_evil_twin_detector.dart';

/// Inspector pasivo de seguridad Wi-Fi y analizador de archivos `.pcap` (PCAPdroid/Wireshark).
abstract final class BotWifiAuditTool {
  static const _channel = MethodChannel('dev.nanoai.mobile/wifi_audit');
  static const _perms = MethodChannel(NanoRuntimeChannels.devicePermissions);

  /// Pide ubicación + Wi‑Fi cercano (Android 13+) antes de leer APs.
  /// Devuelve true si el canal nativo no existe (desktop/tests) para no bloquear el reporte.
  static Future<bool> _ensureWifiPermission() async {
    try {
      return await _perms.invokeMethod<bool>('requestWifiAudit') ?? false;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    }
  }

  /// Ejecuta auditoría pasiva de la conexión Wi-Fi activa y redes cercanas visibles.
  static Future<String> auditWifi() async {
    if (!await _ensureWifiPermission()) {
      return '[wifi] Permiso de ubicación/Wi‑Fi cercano denegado. Concédelo y reintenta.';
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('auditWifi');
      if (raw == null) return '[wifi] El subsistema Wi-Fi no devolvió datos.';

      final hasLoc = raw['hasLocationPermission'] == true;
      final active = (raw['active'] as Map?) ?? const {};
      final networks = (raw['networks'] as List?)?.whereType<Map>().toList() ?? const [];
      final scanStarted = raw['scanStarted'] == true;
      final scanAgeMs = (raw['scanAgeMs'] as num?)?.toInt() ?? -1;

      final buf = StringBuffer()
        ..writeln('=== AUDITORÍA PASIVA WI-FI (Android sin root) ===')
        ..writeln('Wi-Fi activo: ${active['wifiEnabled'] == true ? 'Sí' : 'No'}')
        ..writeln('Escaneo: ${scanStarted ? "iniciado" : "en caché"} · Antigüedad: ${_scanAgeLabel(scanAgeMs)}')
        ..writeln('Red conectada: ${active['ssid'] ?? 'Desconocida'} (${active['bssid'] ?? ''})')
        ..writeln('Seguridad activa: ${(active['securityType']?.toString().isNotEmpty == true) ? active['securityType'] : 'N/A'}')
        ..writeln('Señal: ${active['rssiDbm']} dBm · Velocidad: ${active['linkSpeedMbps']} Mbps · Frec: ${active['frequencyMhz']} MHz')
        ..writeln('IPv4 local: ${(active['ipv4'] as List?)?.join(', ') ?? 'N/A'}')
        ..writeln('Gateway (Router): ${(active['gateways'] as List?)?.join(', ') ?? 'N/A'}')
        ..writeln('DNS: ${(active['dns'] as List?)?.join(', ') ?? 'N/A'}');

      if (!hasLoc) {
        buf.writeln('\n[WARN] Permiso de ubicación solicitado. Acéptalo en pantalla y vuelve a pulsar "Auditar Wi-Fi" para ver SSID y redes cercanas.');
        return buf.toString().trim();
      }

      buf.writeln('\n=== REDES CERCANAS DETECTADAS (${networks.length}) ===');
      if (networks.isEmpty) {
        buf.writeln('Sin resultados en caché de escaneo (verifica que la Ubicación del teléfono esté encendida).');
        return buf.toString().trim();
      }
      if (scanAgeMs > 120000) {
        buf.writeln('[WARN] Resultados con más de 2 min de antigüedad: Android limita los escaneos en segundo plano.');
      }

      var insecureCount = 0;
      for (final net in networks) {
        final sec = (net['security'] ?? '').toString();
        final isWeak = sec.contains('INSEGURO') || sec.contains('legado');
        if (isWeak) insecureCount++;
        final tag = isWeak ? '[WARN]' : '[OK]';
        final std = (net['wifiStandard'] ?? '').toString();
        final width = (net['channelWidth'] ?? '').toString();
        final wpsTag = net['wpsEnabled'] == true ? ' · [WPS]' : '';
        final radio = [if (std.isNotEmpty) std, if (width.isNotEmpty) width].join(' ');
        final radioSuffix = radio.isNotEmpty ? ' · $radio' : '';
        buf.writeln(
          '- $tag ${net['ssid']} · $sec$wpsTag · ${net['band']} (ch ${net['channel']})$radioSuffix · ${net['rssiDbm']} dBm',
        );
      }
      if (insecureCount > 0) {
        buf.writeln('\n[WARN] Se detectaron $insecureCount red(es) con cifrado débil o abierto. Asegúrate de que tu router use WPA2-AES o WPA3.');
      }
      final channelSummary = WifiChannelAnalyzer.summarize(networks);
      if (channelSummary.isNotEmpty) {
        buf.writeln('\n$channelSummary');
      }
      final twinAlerts = WifiEvilTwinDetector.detect(networks);
      if (twinAlerts.isNotEmpty) {
        buf.writeln('\n=== INDICADORES PASIVOS DE EVIL TWIN / ROGUE AP ===');
        for (final alert in twinAlerts) {
          buf.writeln('- [WARN] $alert');
        }
      }
      return buf.toString().trim();
    } on PlatformException catch (e) {
      return '[wifi] Error leyendo estado Wi-Fi: ${e.message ?? e.code}';
    }
  }

  /// Etiqueta legible de la edad del último escaneo; -1 significa sin datos.
  static String _scanAgeLabel(int ms) {
    if (ms < 0) return 'sin datos';
    if (ms < 1000) return '${ms}ms';
    if (ms < 60000) return '${(ms / 1000).round()}s';
    return '${(ms / 60000).round()}min';
  }

  /// Analiza un archivo `.pcap` propio (PCAPdroid/Wireshark) 100% offline con [PcapDeepAnalyzer].
  static Future<String> inspectPcapFile(String rawPath) async {
    final path = rawPath.trim().replaceAll('"', '');
    if (path.isEmpty) return 'Uso: pcap: /ruta/captura.pcap (o usa el botón Analizar PCAP SAF).';
    final file = File(path);
    if (!await file.exists()) return '[pcap] Archivo no encontrado: $path';
    if (await file.length() > 64 * 1024 * 1024) {
      return '[pcap] Archivo supera el límite seguro de 64 MB.';
    }

    final bytes = await file.readAsBytes();
    final report = PcapDeepAnalyzer.analyzeBytes(bytes);
    if (report.error != null) return '[pcap] ${report.error}';

    final sizeKb = (bytes.length / 1024).toStringAsFixed(1);
    return '=== ANÁLISIS FORENSE PCAP · ${file.uri.pathSegments.last} ($sizeKb KB) ===\n'
        '${report.toText()}';
  }
}
