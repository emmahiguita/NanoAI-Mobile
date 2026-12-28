// network_capability_manager.dart — Auditoría determinista de capacidades de red sin root.
// QUÉ HACE: Detecta interfaces activas, coexistencia de VPN (tun/ppp/wg), binarios de
// auditoría en Termux/Kali y ejecuta escaneos TCP connect (sin CAP_NET_RAW).
// CÓMO FUNCIONA: Usa NetworkInterface.list, sockets TCP nativos de Dart y chequeo de FS.
// POR QUÉ: Permite a Nano Mobile conocer sus capacidades reales de red en Android sin root (< 199 líneas).
library;

import 'dart:io';

import 'tcp_port_scanner.dart';

export 'tcp_port_scanner.dart' show TcpPortProbeResult;

/// Estado verificado de las capacidades de red y auditoría del dispositivo.
class NetworkCapabilityReport {
  final List<String> activeInterfaces;
  final bool vpnActive;
  final List<String> vpnInterfaces;
  final String? capturesDir;
  final Map<String, bool> availableTools;

  const NetworkCapabilityReport({
    required this.activeInterfaces,
    required this.vpnActive,
    required this.vpnInterfaces,
    required this.capturesDir,
    required this.availableTools,
  });
}

/// Gestor de capacidades de red de Nano Mobile (Nivel 1: Android sin root).
class NetworkCapabilityManager {
  const NetworkCapabilityManager._();

  /// Puertos estándar para descubrimiento rápido TCP connect sin raw sockets.
  static const List<int> defaultAuditPorts = [
    21,
    22,
    53,
    80,
    443,
    445,
    3306,
    5432,
    5555,
    8000,
    8080,
    8443,
  ];

  /// Inspecciona interfaces, VPN activa, directorio puente de capturas y binarios Linux.
  static Future<NetworkCapabilityReport> inspectCapabilities({
    String? baseDir,
    String? usrDir,
    String? kaliRoot,
  }) async {
    final active = <String>[];
    final vpnIfaces = <String>[];

    try {
      final interfaces = await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.any,
      );
      for (final iface in interfaces) {
        final addrs = iface.addresses.map((a) => a.address).join(', ');
        active.add('${iface.name} ($addrs)');
        final lower = iface.name.toLowerCase();
        if (lower.startsWith('tun') ||
            lower.startsWith('ppp') ||
            lower.startsWith('wg') ||
            lower.startsWith('tap')) {
          vpnIfaces.add(iface.name);
        }
      }
    } catch (_) {
      // Si el SO restringe la enumeración, devolvemos listas vacías sin inventar estado.
    }

    String? capturesDir;
    if (baseDir != null && baseDir.isNotEmpty) {
      final dir = Directory('$baseDir/captures');
      try {
        if (!dir.existsSync()) {
          dir.createSync(recursive: true);
        }
        capturesDir = dir.path;
      } catch (_) {}
    }

    final tools = <String, bool>{
      'nmap': _hasBinary('nmap', usrDir: usrDir, kaliRoot: kaliRoot),
      'nuclei': _hasBinary('nuclei', usrDir: usrDir, kaliRoot: kaliRoot),
      'subfinder': _hasBinary('subfinder', usrDir: usrDir, kaliRoot: kaliRoot),
      'testssl.sh': _hasBinary('testssl.sh', usrDir: usrDir, kaliRoot: kaliRoot),
      'tshark': _hasBinary('tshark', usrDir: usrDir, kaliRoot: kaliRoot),
      'tcpdump': _hasBinary('tcpdump', usrDir: usrDir, kaliRoot: kaliRoot),
      'nc': _hasBinary('nc', usrDir: usrDir, kaliRoot: kaliRoot),
      'socat': _hasBinary('socat', usrDir: usrDir, kaliRoot: kaliRoot),
      'curl': _hasBinary('curl', usrDir: usrDir, kaliRoot: kaliRoot),
    };

    return NetworkCapabilityReport(
      activeInterfaces: active,
      vpnActive: vpnIfaces.isNotEmpty,
      vpnInterfaces: vpnIfaces,
      capturesDir: capturesDir,
      availableTools: tools,
    );
  }

  /// Comprueba si un binario existe en el rootfs Termux o en el rootfs de Kali PRoot.
  static bool _hasBinary(
    String name, {
    String? usrDir,
    String? kaliRoot,
  }) {
    final candidates = <String>[
      if (usrDir != null && usrDir.isNotEmpty) '$usrDir/bin/$name',
      if (usrDir != null && usrDir.isNotEmpty) '$usrDir/bin/applets/$name',
      if (kaliRoot != null && kaliRoot.isNotEmpty) '$kaliRoot/usr/bin/$name',
      if (kaliRoot != null && kaliRoot.isNotEmpty) '$kaliRoot/usr/sbin/$name',
      if (kaliRoot != null && kaliRoot.isNotEmpty) '$kaliRoot/bin/$name',
    ];
    for (final path in candidates) {
      if (File(path).existsSync()) return true;
    }
    return false;
  }

  /// Ejecuta un barrido TCP connect concurrente acotado (`nmap -sT`) sin root,
  /// delegando en [TcpPortScanner] con banner grabbing pasivo opcional.
  static Future<List<TcpPortProbeResult>> scanTcpPorts(
    String host, {
    List<int> ports = defaultAuditPorts,
    Duration timeout = const Duration(milliseconds: 900),
    int maxConcurrency = 6,
    bool grabBanner = false,
  }) => TcpPortScanner.scan(
    host,
    ports: ports,
    timeout: timeout,
    maxConcurrency: maxConcurrency,
    grabBanner: grabBanner,
  );
}
