// bot_live_capture_tool.dart — Comandos `captura:` / `pcapdroid:` en vivo.
// QUÉ HACE: Inicia, detiene y consulta la captura de PCAPdroid y analiza el .pcap
//   resultante con el inspector forense existente.
// CÓMO FUNCIONA: Delega en PcapdroidController (UDP exporter en loopback) y en
//   BotWifiAuditTool.inspectPcapFile tras detener la sesión.
// POR QUÉ EXISTE: Da al bot Auditor captura real del propio dispositivo sin root.
library;

import '../../../../core/services/pcapdroid_controller.dart';
import '../../domain/bot/bot_definition.dart';
import '../../domain/bot/bot_event.dart';
import '../execution/agent_tool_dispatcher.dart';
import 'bot_capability_tool.dart';
import 'bot_capture_action.dart';
import 'bot_execution_result.dart';
import 'bot_lan_probe_tool.dart';
import 'bot_root_tool.dart';
import 'bot_wifi_audit_tool.dart';

/// Despachador de captura PCAPdroid en vivo para el bot Auditor.
abstract final class BotLiveCaptureTool {
  /// Reproduce únicamente la propuesta de captura aprobada en Studio, con los
  /// argumentos y permisos que todavía sean válidos al pulsar el botón.
  static Future<BotExecutionResult?> confirmPending(
    BotDefinition bot,
    BotEvent event,
    ToolCall call, {
    required bool approvedByOwner,
  }) async {
    final action = BotCaptureAction.forTool(call.tool);
    if (action == null) return null;
    final argument = action.argumentFor(call);
    if (!approvedByOwner ||
        event.payload['pending_call'] is! Map ||
        argument == null ||
        !action.allowed(bot)) {
      return BotExecutionResult.error(
        botId: bot.id,
        event: event,
        errorMessage: 'La captura requiere una orden local autorizada.',
      );
    }
    return tryExecute(bot, 'captura:$argument');
  }

  /// Ejecuta `captura:start|stop|estado|abrir`; devuelve null si no aplica.
  static Future<BotExecutionResult?> tryExecute(
    BotDefinition bot,
    String text,
  ) async {
    final root = await BotRootTool.tryExecute(bot, text);
    if (root != null) return root;
    final caps = await BotCapabilityTool.tryExecute(bot, text);
    if (caps != null) return caps;
    final lan = await BotLanProbeTool.tryExecute(bot, text);
    if (lan != null) return lan;
    if (!BotCaptureAction.isCommand(text)) return null;
    final arg = text.substring(text.indexOf(':') + 1).trim();
    final action = BotCaptureAction.forArgument(arg);
    if (action == null || !action.allowed(bot)) {
      return BotExecutionResult(
        botId: bot.id,
        eventId: 'capture_denied',
        isSuccess: false,
        responseMessage: action == null
            ? 'Usa captura:start, captura:stop, captura:estado o captura:abrir.'
            : 'El perfil no permite esta operación de PCAPdroid.',
      );
    }
    final sw = Stopwatch()..start();
    final (tool, out) = await run(arg);
    if (tool == null) return null;
    sw.stop();
    return BotExecutionResult(
      botId: bot.id,
      eventId: 'live_${DateTime.now().millisecondsSinceEpoch}',
      responseMessage: out,
      executedTools: [tool],
      isSuccess: out.trim().isNotEmpty && !out.startsWith('[captura] Error'),
      executionDurationMs: sw.elapsedMilliseconds,
      reasoningSummary: 'Captura PCAPdroid $tool',
    );
  }

  /// Ejecuta una orden suelta y devuelve `(toolName, salida)`.
  static Future<(String?, String)> run(String arg) async {
    final a = arg.toLowerCase();
    try {
      if (a == 'start' || a.startsWith('start ')) {
        final rawArgs = arg.length > 5 ? arg.substring(5).trim() : '';
        final tokens = rawArgs.isEmpty ? const <String>[] : rawArgs.split(RegExp(r'\s+'));
        final blockQuic = tokens.any((t) => t.toLowerCase() == '--noquic' || t.toLowerCase() == 'noquic');
        final filter = tokens
            .where((t) => t.toLowerCase() != '--noquic' && t.toLowerCase() != 'noquic')
            .join(' ')
            .trim();
        final r = await PcapdroidController.start(
          appFilter: filter.isEmpty ? null : filter,
          blockQuic: blockQuic,
        );
        return ('security.pcapdroid_start', '${r.message}\nArchivo: ${r.path}');
      }
      if (a == 'stop') {
        final r = await PcapdroidController.stop();
        if (r == null) {
          return (
            'security.pcapdroid_stop',
            '[captura] Error: no hay captura activa.',
          );
        }
        if (r.packets == 0) {
          return (
            'security.pcapdroid_stop',
            '[captura] Error de análisis. ${r.message} Sin registros para analizar.',
          );
        }
        final analysis = await BotWifiAuditTool.inspectPcapFile(r.path);
        if (analysis.trim().isEmpty || analysis.startsWith('[pcap]')) {
          return (
            'security.pcapdroid_stop',
            '[captura] Error de análisis. ${r.message}\n$analysis',
          );
        }
        return ('security.pcapdroid_stop', '${r.message}\n\n$analysis');
      }
      if (a == 'estado' || a == 'status') {
        return (
          'security.pcapdroid_status',
          await PcapdroidController.status(),
        );
      }
      if (a == 'abrir' || a == 'open') {
        final ok = await PcapdroidController.open();
        return (
          'security.pcapdroid_open',
          ok
              ? '[captura] PCAPdroid abierto. Autoriza el control en su menú Control Permissions.'
              : '[captura] Error: PCAPdroid no está instalado.',
        );
      }
      return (null, '');
    } catch (e) {
      return ('security.pcapdroid_error', '[captura] Error: $e');
    }
  }
}
