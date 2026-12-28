// network_audit_commands.dart — Comandos de terminal para auditoría de red y PCAP sin root.
// QUÉ HACE: Conecta NetworkCapabilityManager y PcapCaptureBridge con los comandos `net` y `pcap`.
// CÓMO FUNCIONA: Consulta capacidades reales, ejecuta barridos TCP connect y analiza archivos PCAP.
// POR QUÉ: Mantiene NetworkPlugin limpio (< 199 líneas) y ofrece diagnóstico determinista en terminal.
library;

import 'dart:io';

import '../../../core/services/network_capability_manager.dart';
import '../../../core/services/pcap_capture_bridge.dart';
import '../../../core/services/termux_external_bridge.dart';
import '../terminal_types.dart';
import '../terminalservices.dart';

/// Comandos de auditoría de red sin root para el registro de `NetworkPlugin`.
class NetworkAuditCommands {
  const NetworkAuditCommands._();

  /// Imprime el reporte de capacidades reales de red, coexistencia VPN y binarios instalados.
  static Future<void> printCapabilities(
    TerminalServices s,
    void Function(String, Ln) o,
  ) async {
    o('=== Capacidades de Auditoría de Red (Sin Root) ===', Ln.header);
    final report = await NetworkCapabilityManager.inspectCapabilities(
      baseDir: s.shell?.baseDir,
      usrDir: s.shell?.usrDir ?? s.rootfs?.usrDir,
      kaliRoot: s.kali?.kaliRoot,
    );

    if (report.activeInterfaces.isEmpty) {
      o('  Interfaces: ninguna detectada', Ln.warn);
    } else {
      for (final iface in report.activeInterfaces) {
        o('  • Interfaz: $iface', Ln.info);
      }
    }

    if (report.vpnActive) {
      o(
        '  • VPN activa detectada (${report.vpnInterfaces.join(", ")}): '
        'Android permite 1 VpnService activo por perfil.',
        Ln.warn,
      );
    } else {
      o('  • Slot VpnService: libre (compatible con captura PCAPdroid)', Ln.success);
    }

    o(
      '  • Directorio puente PCAP: ${report.capturesDir ?? "no inicializado"}',
      Ln.info,
    );

    final installed = report.availableTools.entries
        .where((e) => e.value)
        .map((e) => e.key)
        .toList();
    final missing = report.availableTools.entries
        .where((e) => !e.value)
        .map((e) => e.key)
        .toList();

    o(
      '  • Herramientas listas: ${installed.isEmpty ? "ninguna" : installed.join(", ")}',
      installed.isEmpty ? Ln.warn : Ln.success,
    );
    if (missing.isNotEmpty) {
      o('  • Pendientes de instalar: ${missing.join(", ")}', Ln.info);
    }
    final health = await TermuxExternalBridge.inspect();
    if (health != null) {
      o(TermuxExternalBridge.formatHealthSummary(health), Ln.info);
    }
  }

  /// True solo para destinos de LAN privada (RFC1918, CGNAT, link-local, loopback, .local/.lan).
  /// Impide que la terminal se use como escáner contra hosts públicos sin autorización.
  static bool _isPrivateTarget(String host) {
    final h = host.toLowerCase();
    if (h == 'localhost' || h.endsWith('.local') || h.endsWith('.lan')) return true;
    final addr = InternetAddress.tryParse(h);
    if (addr == null) return false;
    final b = addr.rawAddress;
    if (b.length == 4) {
      final a = b[0];
      if (a == 10 || a == 127) return true;
      if (a == 172 && b[1] >= 16 && b[1] <= 31) return true;
      if (a == 192 && b[1] == 168) return true;
      if (a == 169 && b[1] == 254) return true;
      if (a == 100 && b[1] >= 64 && b[1] <= 127) return true;
      return false;
    }
    if (b.length == 16) {
      final linkLocal = b[0] == 0xfe && (b[1] & 0xc0) == 0x80;
      final uniqueLocal = (b[0] & 0xfe) == 0xfc;
      final loopback = b.take(15).every((x) => x == 0) && b[15] == 1;
      return linkLocal || uniqueLocal || loopback;
    }
    return false;
  }

  /// Ejecuta un escaneo TCP connect (`Socket.connect`) sobre los puertos comunes de [host].
  static Future<void> runTcpScan(
    String host,
    void Function(String, Ln) o,
  ) async {
    final target = host.trim();
    if (target.isEmpty) {
      o('Uso: net scan <ip-o-host>', Ln.stderr);
      return;
    }
    if (!_isPrivateTarget(target)) {
      o(
        'net scan: "$target" está fuera de tu LAN privada. '
        'Los hosts públicos se autorizan solo desde el Scope del bot Auditor.',
        Ln.warn,
      );
      return;
    }
    o('=== Escaneo TCP Connect (Sin Root): $target ===', Ln.header);
    try {
      final results = await NetworkCapabilityManager.scanTcpPorts(
        target,
        grabBanner: true,
      );
      final openPorts = results.where((r) => r.open).toList();
      if (openPorts.isEmpty) {
        o(
          '  Sin puertos abiertos en la lista estándar (${results.length} probados).',
          Ln.warn,
        );
        return;
      }
      for (final p in openPorts) {
        final info = p.banner.isNotEmpty ? ' · ${p.banner}' : '';
        o('  [OPEN] TCP/${p.port} (${p.elapsedMs} ms)$info', Ln.success);
      }
      o(
        '  Resumen: ${openPorts.length}/${results.length} puertos abiertos.',
        Ln.info,
      );
    } catch (e) {
      o('net scan error: $e', Ln.stderr);
    }
  }

  /// Gestiona el subcomando `pcap` (`list`, `analyze <file>`, `guide`).
  static Future<void> handlePcapCommand(
    List<String> args,
    TerminalServices s,
    void Function(String, Ln) o,
  ) async {
    final sub = args.isNotEmpty ? args.first.toLowerCase() : 'list';
    final baseDir = s.shell?.baseDir;

    switch (sub) {
      case 'list':
      case 'ls':
        final files = PcapCaptureBridge.listCaptures(baseDir);
        o('=== Capturas PCAP Disponibles ===', Ln.header);
        if (files.isEmpty) {
          final dir = PcapCaptureBridge.ensureCapturesDir(baseDir);
          o('  No hay archivos .pcap/.pcapng en ${dir?.path ?? "captures/"}.', Ln.info);
          o('  Usa "pcap guide" para ver cómo importar desde PCAPdroid.', Ln.info);
          return;
        }
        for (final f in files) {
          final status = f.validHeader ? '[VALID]' : '[INVALID]';
          o(
            '  $status ${f.name} — ${f.format} (${f.sizeBytes} bytes)',
            f.validHeader ? Ln.success : Ln.warn,
          );
        }
        break;
      case 'analyze':
        if (args.length < 2) {
          o('Uso: pcap analyze <nombre.pcap>', Ln.stderr);
          return;
        }
        o('=== Analizando Captura: ${args[1]} ===', Ln.header);
        await PcapCaptureBridge.analyzeCapture(
          fileName: args[1],
          baseDir: baseDir,
          shell: s.shell,
          kali: s.kali,
          onOut: (line) => o(line, Ln.stdout),
          onErr: (line) => o(line, Ln.stderr),
        );
        break;
      case 'guide':
      default:
        final dir = PcapCaptureBridge.ensureCapturesDir(baseDir);
        o('=== Puente PCAP Sin Root ===', Ln.header);
        o('  1. Directorio puente: ${dir?.path ?? "files/nano/captures"}', Ln.info);
        o('  2. Guarda o copia tu captura .pcap de PCAPdroid en esa ruta.', Ln.info);
        o('  3. Ejecuta "pcap list" para verificar su cabecera binaria.', Ln.info);
        o('  4. Ejecuta "pcap analyze <archivo.pcap>" para extraer métricas con TShark/tcpdump.', Ln.info);
        break;
    }
  }
}
