// network_capability_manager.dart — Auditoría determinista de capacidades de red sin root.
// QUÉ HACE: Detecta interfaces activas, coexistencia de VPN (tun/ppp/wg), binarios de
// auditoría en Termux/Kali y ejecuta escaneos TCP connect (sin CAP_NET_RAW).
// CÓMO FUNCIONA: Usa NetworkInterface.list, sockets TCP nativos de Dart y chequeo de FS.
// POR QUÉ: Permite a Nano Mobile conocer sus capacidades reales de red en Android sin root (< 199 líneas).
library;

import 'dart:io';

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

/// Resultado de la comprobación TCP connect sobre un puerto individual.
class TcpPortProbeResult {
  final int port;
  final bool open;
  final int elapsedMs;

  const TcpPortProbeResult({
    required this.port,
    required this.open,
    required this.elapsedMs,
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

  /// Ejecuta un barrido TCP connect (equivalente a `nmap -sT`) compatible con Android sin root.
  static Future<List<TcpPortProbeResult>> scanTcpPorts(
    String host, {
    List<int> ports = defaultAuditPorts,
    Duration timeout = const Duration(milliseconds: 900),
  }) async {
    final cleanHost = host.trim();
    if (cleanHost.isEmpty ||
        !RegExp(r'^[a-zA-Z0-9.\-:]+$').hasMatch(cleanHost)) {
      throw ArgumentError('Host inválido para escaneo TCP: "$host"');
    }

    final results = <TcpPortProbeResult>[];
    for (final port in ports) {
      if (port < 1 || port > 65535) continue;
      final sw = Stopwatch()..start();
      Socket? sock;
      try {
        sock = await Socket.connect(cleanHost, port, timeout: timeout);
        sw.stop();
        results.add(
          TcpPortProbeResult(
            port: port,
            open: true,
            elapsedMs: sw.elapsedMilliseconds,
          ),
        );
      } catch (_) {
        sw.stop();
        results.add(
          TcpPortProbeResult(
            port: port,
            open: false,
            elapsedMs: sw.elapsedMilliseconds,
          ),
        );
      } finally {
        await sock?.close();
      }
    }
    return results;
  }
}
