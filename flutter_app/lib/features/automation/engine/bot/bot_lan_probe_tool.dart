// bot_lan_probe_tool.dart — Inventario LAN/Wi-Fi y consumo por UID vía Shizuku.
// QUÉ HACE: Resuelve `lan:*`, `consumo:<paquete>` y `netstats:<paquete>`.
// CÓMO FUNCIONA: ShizukuLanProbe (ip neigh/cmd wifi/netstats), SSDP y mDNS.
// POR QUÉ EXISTE: Da inventario real de la red propia sin root ni captura de tráfico.
library;

import '../../../../core/services/mdns_discovery.dart';
import '../../../../core/services/shizuku_lan_probe.dart';
import '../../../../core/services/ssdp_discovery.dart';
import '../../domain/bot/bot_definition.dart';
import 'bot_execution_result.dart';

/// Despachador de sondas LAN/Wi-Fi tipadas para el bot Auditor.
abstract final class BotLanProbeTool {
  /// Ejecuta la sonda correspondiente; null si el texto no aplica.
  static Future<BotExecutionResult?> tryExecute(
    BotDefinition bot,
    String text,
  ) async {
    final lower = text.trim().toLowerCase();
    final sw = Stopwatch()..start();
    if (lower.startsWith('consumo:') || lower.startsWith('netstats:')) {
      final pkg = text.substring(text.indexOf(':') + 1).trim();
      if (pkg.isEmpty) return null;
      final output = await runTool('security.netstats_uid', packageName: pkg);
      return _done(bot, sw, 'security.netstats_uid', output ?? '');
    }
    if (!lower.startsWith('lan:') && !lower.startsWith('shizuku_lan:')) {
      return null;
    }
    final arg = text.substring(text.indexOf(':') + 1).trim().toLowerCase();
    final tool = switch (arg) {
      'vecinos' || 'peers' || 'arp' => 'security.lan_neighbors',
      'aps' || 'wifi' => 'security.wifi_shell_scan',
      'ssdp' || 'descubrir' => 'security.ssdp_discovery',
      'mdns' => 'security.mdns_discovery',
      'todo' || 'all' => 'security.lan_sweep',
      _ => null,
    };
    if (tool == null) return null;
    final out = await runTool(tool);
    if (out == null) return null;
    return _done(bot, sw, tool, out);
  }

  /// Ejecuta una herramienta declarada de LAN para que ReAct y los comandos usen el mismo backend.
  static Future<String?> runTool(String tool, {String packageName = ''}) async {
    try {
      switch (tool) {
        case 'security.netstats_uid':
          if (packageName.trim().isEmpty) {
            return '[lan] Error: falta el nombre del paquete Android.';
          }
          return ShizukuLanProbe.netStatsReport(packageName.trim());
        case 'security.lan_neighbors':
          return ShizukuLanProbe.peersReport();
        case 'security.wifi_shell_scan':
          return ShizukuLanProbe.apsReport();
        case 'security.ssdp_discovery':
          return _ssdpReport(await SsdpDiscovery.discover());
        case 'security.mdns_discovery':
          return _mdnsReport(await MdnsDiscovery.discover());
        case 'security.lan_sweep':
          return '${await ShizukuLanProbe.peersReport()}\n\n'
              '${await ShizukuLanProbe.apsReport()}\n\n'
              '${_ssdpReport(await SsdpDiscovery.discover())}\n\n'
              '${_mdnsReport(await MdnsDiscovery.discover())}';
        default:
          return null;
      }
    } catch (_) {
      return '[lan] Error: no se pudo consultar el subsistema de red/permisos.';
    }
  }

  static BotExecutionResult _done(
    BotDefinition bot,
    Stopwatch sw,
    String tool,
    String out,
  ) {
    sw.stop();
    return BotExecutionResult(
      botId: bot.id,
      eventId: 'lan_${DateTime.now().millisecondsSinceEpoch}',
      responseMessage: out,
      executedTools: [tool],
      isSuccess: !out.startsWith('[lan] Error'),
      executionDurationMs: sw.elapsedMilliseconds,
      reasoningSummary: 'Sonda LAN $tool',
    );
  }

  static String _ssdpReport(List<SsdpDevice> devices) {
    final buf = StringBuffer('=== DESCUBRIMIENTO SSDP/UPnP ===\n');
    if (devices.isEmpty) {
      buf.writeln('Sin respuestas (revisa red local, firewall o multicast).');
    } else {
      for (final device in devices) {
        buf.writeln(
          '- ${device.st.isEmpty ? "servicio" : device.st} · '
          '${device.server.isEmpty ? "sin server" : device.server}',
        );
        if (device.location.isNotEmpty) buf.writeln('  ${device.location}');
      }
    }
    return buf.toString().trim();
  }

  static String _mdnsReport(List<MdnsService> services) {
    final buf = StringBuffer('=== DESCUBRIMIENTO mDNS/DNS-SD ===\n');
    if (services.isEmpty) {
      buf.writeln('Sin servicios (red local o tipos no anunciados).');
    } else {
      for (final service in services) {
        buf.writeln('- ${service.name} · ${service.type}');
      }
    }
    return buf.toString().trim();
  }
}
