import '../../../../core/services/security_backends.dart';
import '../../application/bot/bot_security_scope_store.dart';
import '../../domain/bot/bot_definition.dart';
import '../execution/agent_tool_dispatcher.dart';
import '../execution/tool_registry.dart' show PolicyVerdict;
import 'bot_apk_forensics_tool.dart';
import 'bot_crypto_inventory_tool.dart';
import 'bot_capture_action.dart';
import 'bot_live_capture_tool.dart';
import 'bot_lan_probe_tool.dart';
import 'bot_privacy_net_tool.dart';
import 'bot_security_access.dart';
import 'bot_security_drift.dart';
import 'bot_security_playbook.dart';
import 'bot_secret_password_tool.dart';
import 'bot_web_bug_nav_tool.dart';
import 'bot_wifi_audit_tool.dart';
import 'purple_ai_security_lab.dart';

/// Enruta las acciones ReAct de seguridad al mismo backend usado por comandos locales.
abstract final class BotSecurityReactTools {
  static final _failure = RegExp(
    r'^\[(wifi|pcap|forense|secretos|crypto|bugs_web|spyware)\]|^\[(captura|caps|lan)\]\s*Error\b',
  );

  /// Reconoce fallos de herramientas sin confundirlos con hallazgos o salidas vacías.
  static bool isFailureOutput(String output) =>
      output.trim().isEmpty || _failure.hasMatch(output.trim());

  /// Aplica alcance, ejecuta solo herramientas conocidas y tipa los errores devueltos.
  static Future<ToolOutcome?> execute(
    BotDefinition bot,
    ToolCall call, {
    bool ownerInitiated = false,
  }) async {
    if (call.tool.startsWith('security.') &&
        (!ownerInitiated || !BotSecurityAccess.isEnabled(bot))) {
      return const ToolOutcome(
        verdict: PolicyVerdict.denied,
        feedback:
            'La auditoría del dispositivo requiere una orden local y la habilidad de seguridad.',
        executionStatus: ToolExecutionStatus.failed,
      );
    }
    if (!BotSecurityAccess.isEnabled(bot)) return null;
    const fileReaders = {
      'security.apk_forensics',
      'security.secret_scanner',
      'security.crypto_inventory',
      'security.pcap_forensics',
    };
    if (call.tool.startsWith('security.') &&
        (!bot.enabled ||
            !bot.permissions.canExecute(call.tool) ||
            (fileReaders.contains(call.tool) &&
                !bot.permissions.allowFileSystemRead))) {
      return const ToolOutcome(
        verdict: PolicyVerdict.denied,
        feedback: 'El perfil no permite ejecutar esta herramienta.',
        executionStatus: ToolExecutionStatus.failed,
      );
    }
    if (call.tool == 'security.secret_generator') {
      return const ToolOutcome(
        verdict: PolicyVerdict.denied,
        feedback:
            'Para ver la clave solo en tu dispositivo, usa el comando local genclave:.',
        executionStatus: ToolExecutionStatus.failed,
      );
    }
    final capture = BotCaptureAction.forTool(call.tool);
    if (capture != null) {
      if (capture == BotCaptureAction.status &&
          capture.argumentFor(call) != null) {
        final (_, message) = await BotLiveCaptureTool.run(capture.command);
        return ToolOutcome(
          verdict: PolicyVerdict.allow,
          feedback: message,
          executionStatus: isFailureOutput(message)
              ? ToolExecutionStatus.failed
              : ToolExecutionStatus.completed,
        );
      }
      return capture.propose(call);
    }
    final probeText = [
      call.textArg ?? '',
      call.pathArg?.toString() ?? '',
      call.args?['url']?.toString() ?? '',
      call.args?['command']?.toString() ?? '',
    ].join(' ').trim();
    if (probeText.isNotEmpty) {
      final error = await BotSecurityScopeStore.instance.checkInputAgainstScope(
        probeText,
      );
      if (error != null) {
        return ToolOutcome(
          verdict: PolicyVerdict.denied,
          feedback: error,
          executionStatus: ToolExecutionStatus.failed,
        );
      }
    }

    final path = (call.pathArg ?? call.textArg ?? '').trim();
    final package = (call.args?['package'] ?? call.args?['uid'] ?? path)
        .toString();
    String? output;
    try {
      output = await _run(bot, call.tool, path: path, package: package);
    } catch (_) {
      return const ToolOutcome(
        verdict: PolicyVerdict.allow,
        feedback:
            '[security] Error: la herramienta no pudo completar la consulta.',
        executionStatus: ToolExecutionStatus.failed,
      );
    }
    if (output == null) return null;
    final failed = isFailureOutput(output);
    return ToolOutcome(
      verdict: PolicyVerdict.allow,
      feedback: output,
      executionStatus: failed
          ? ToolExecutionStatus.failed
          : ToolExecutionStatus.completed,
    );
  }

  /// Convierte cada nombre publicado en el catálogo en una operación real existente.
  static Future<String?> _run(
    BotDefinition bot,
    String tool, {
    required String path,
    required String package,
  }) async {
    switch (tool) {
      case 'security.wifi_audit':
        return BotWifiAuditTool.auditWifi();
      case 'security.web_bug_nav_audit':
        return BotWebBugNavTool.auditSite(path);
      case 'security.spyware_audit':
        return BotPrivacyNetTool.auditSpyware();
      case 'security.network_throttling':
        return BotPrivacyNetTool.auditNetworkThrottling();
      case 'security.capability_probe':
        return BotSecurityDrift.runCapabilityProbe();
      case 'security.apk_forensics':
        return BotApkForensicsTool.inspectPath(path);
      case 'security.secret_scanner':
        return BotSecretPasswordTool.scanPath(path);
      case 'security.crypto_inventory':
        return BotCryptoInventoryTool.scanPath(path);
      case 'security.pcap_forensics':
        return BotWifiAuditTool.inspectPcapFile(path);
      case 'security.netstats_uid':
      case 'security.lan_neighbors':
      case 'security.wifi_shell_scan':
      case 'security.ssdp_discovery':
      case 'security.mdns_discovery':
      case 'security.lan_sweep':
        return BotLanProbeTool.runTool(tool, packageName: package);
      case 'security.capability_matrix':
        return SecurityBackends.report();
      case 'security.full_defensive_audit':
        return BotSecurityPlaybook.runDeviceAndNetworkAudit();
      case 'security.purple_ai_eval':
        return PurpleAiSecurityLab.run(bot);
      default:
        return null;
    }
  }
}
