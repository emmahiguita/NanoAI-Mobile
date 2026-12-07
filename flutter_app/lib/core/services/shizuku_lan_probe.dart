// shizuku_lan_probe.dart — Inventario LAN/Wi-Fi read-only vía Shizuku (UID shell).
// QUÉ HACE: Lee `ip neigh show` y `cmd wifi list-scan-results` y los parsea a modelos.
// CÓMO FUNCIONA: MethodChannel `com.nanoai/device_permissions` hacia el UserService
//   tipado de Shizuku; comandos fijos, sin entrada del usuario y sin root.
// POR QUÉ EXISTE: Da visibilidad real de la LAN y APs cercanos sin capturar tráfico.
library;

import 'package:flutter/services.dart';

/// Vecino de la LAN según la tabla ARP/NDP del dispositivo.
class LanNeighbor {
  final String ip;
  final String iface;
  final String mac;
  final String state;

  const LanNeighbor({
    required this.ip,
    required this.iface,
    required this.mac,
    required this.state,
  });
}

/// AP devuelto por `cmd wifi list-scan-results`.
class WifiShellEntry {
  final String ssid;
  final String bssid;
  final int freqMhz;
  final int level;

  const WifiShellEntry({
    required this.ssid,
    required this.bssid,
    required this.freqMhz,
    required this.level,
  });
}

/// Sonda LAN/Wi-Fi que usa los métodos tipados de Shizuku (solo lectura).
abstract final class ShizukuLanProbe {
  static const _channel = MethodChannel('com.nanoai/device_permissions');

  /// Vecinos ARP/NDP visibles para el dispositivo.
  static Future<List<LanNeighbor>> neighbors() async {
    final raw = await _invoke('lanNeighbors');
    return _parseNeighbors(raw);
  }

  /// APs devueltos por la shell de Wi-Fi.
  static Future<List<WifiShellEntry>> wifiScan() async {
    final raw = await _invoke('wifiScanResults');
    return _parseWifi(raw);
  }

  /// Reporte legible de vecinos LAN para el bot.
  static Future<String> peersReport() async {
    final raw = await _invoke('lanNeighbors');
    if (raw.startsWith('[lan]')) return raw;
    final list = _parseNeighbors(raw);
    final buf = StringBuffer('=== VECINOS LAN (ip neigh vía Shizuku) ===\n');
    if (list.isEmpty) {
      buf.writeln('Sin entradas. ¿Shizuku activo y Wi-Fi conectado?');
      return buf.toString().trim();
    }
    for (final n in list) {
      buf.writeln('- ${n.ip} · ${n.iface} · ${n.mac.isEmpty ? "sin MAC" : n.mac} · ${n.state}');
    }
    return buf.toString().trim();
  }

  /// Reporte legible de APs para el bot.
  static Future<String> apsReport() async {
    final raw = await _invoke('wifiScanResults');
    if (raw.startsWith('[lan]')) return raw;
    final list = _parseWifi(raw);
    final buf = StringBuffer('=== APs (cmd wifi list-scan-results vía Shizuku) ===\n');
    if (list.isEmpty) {
      buf.writeln(raw.trim().isEmpty ? 'Sin resultados.' : 'Formato no reconocido. Salida cruda:\n${raw.trim()}');
      return buf.toString().trim();
    }
    list.sort((a, b) => b.level.compareTo(a.level));
    for (final ap in list) {
      buf.writeln('- ${ap.ssid} · ${ap.bssid} · ${ap.freqMhz} MHz · ${ap.level} dBm');
    }
    return buf.toString().trim();
  }

  /// Mapa paquete → UID de apps instaladas (`pm list packages -U`).
  static Future<Map<String, int>> packageUids() async {
    final raw = await _invoke('packageUids');
    final out = <String, int>{};
    final re = RegExp(r'package:(\S+)\s+uid:(\d+)');
    for (final line in raw.split('\n')) {
      final m = re.firstMatch(line);
      if (m == null) continue;
      final uid = int.tryParse(m[2]!);
      if (uid != null) out[m[1]!] = uid;
    }
    return out;
  }

  /// Consumo de red por UID para [packageName] (`dumpsys netstats --uid`).
  static Future<String> netStatsReport(String packageName) async {
    final pkg = packageName.trim();
    if (pkg.isEmpty) {
      return '[lan] Error: indica el paquete (ej. consumo:com.example).';
    }
    final uids = await packageUids();
    if (uids.isEmpty) {
      return '[lan] Error: no se pudo leer paquetes (¿Shizuku activo?).';
    }
    final uid = uids[pkg];
    if (uid == null) return '[lan] Error: paquete no encontrado ($pkg).';
    final raw = await _invokeWith('networkStats', {'uid': uid});
    final head = '=== CONSUMO POR UID · $pkg (uid $uid) ===\n';
    return raw.trim().isEmpty ? '$head[lan] Error: sin datos.' : '$head${raw.trim()}';
  }

  static Future<String> _invoke(String method) => _invokeWith(method, const {});

  static Future<String> _invokeWith(
    String method,
    Map<String, dynamic> args,
  ) async {
    try {
      return await _channel.invokeMethod<String>(method, args) ?? '';
    } on PlatformException catch (e) {
      return '[lan] Error: ${e.message ?? e.code}';
    } on MissingPluginException {
      return '[lan] Error: canal nativo no disponible.';
    }
  }

  static List<LanNeighbor> _parseNeighbors(String raw) {
    final out = <LanNeighbor>[];
    for (final line in raw.split('\n')) {
      final parts = line.trim().split(RegExp(r'\s+'));
      final dev = parts.indexOf('dev');
      if (dev < 1 || dev + 1 >= parts.length) continue;
      final lladdr = parts.indexOf('lladdr');
      final mac = lladdr >= 0 && lladdr + 1 < parts.length ? parts[lladdr + 1] : '';
      out.add(LanNeighbor(
        ip: parts[0],
        iface: parts[dev + 1],
        mac: mac,
        state: parts.last,
      ));
    }
    return out;
  }

  static List<WifiShellEntry> _parseWifi(String raw) {
    final out = <WifiShellEntry>[];
    final re = RegExp(
      r'SSID:\s*"([^"]*)".*?BSSID:\s*([0-9a-fA-F:]{17}).*?freq:\s*(\d+).*?level:\s*(-?\d+)',
    );
    for (final line in raw.split('\n')) {
      final m = re.firstMatch(line);
      if (m == null) continue;
      out.add(WifiShellEntry(
        ssid: m[1]!,
        bssid: m[2]!,
        freqMhz: int.tryParse(m[3]!) ?? 0,
        level: int.tryParse(m[4]!) ?? 0,
      ));
    }
    return out;
  }
}
