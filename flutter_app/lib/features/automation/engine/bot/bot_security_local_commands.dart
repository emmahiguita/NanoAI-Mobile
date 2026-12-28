// Enruta las órdenes defensivas según su origen. OSV usa un destino HTTPS fijo
// y las órdenes de archivos y contraseñas se resuelven en el dispositivo.
library;

import '../../application/bot/bot_security_scope_store.dart';
import '../../domain/bot/bot_definition.dart';
import '../execution/agent_tool_dispatcher.dart';
import 'bot_capture_action.dart';
import 'bot_execution_result.dart';
import 'bot_live_capture_tool.dart';
import 'bot_osv_lookup.dart';
import 'bot_privacy_net_tool.dart';
import 'bot_local_file_inspection.dart';
import 'bot_local_credentials.dart';
import 'bot_security_drift.dart';
import 'bot_security_evidence_writer.dart';
import 'bot_security_access.dart';
import 'bot_security_playbook.dart';
import 'bot_security_react_tools.dart';
import 'bot_web_bug_nav_tool.dart';
import 'bot_wifi_audit_tool.dart';
import 'purple_ai_security_lab.dart';

/// Aplica la política de acceso de Studio antes de ejecutar o registrar una consulta.
abstract final class BotSecurityLocalCommands {
  /// Indica si [botId] corresponde a un bot Auditor con Scope, Ledger SHA-256 y PDF.
  static bool isAuditorBot(String botId) =>
      botId == 'bot_cybersecurity_auditor' ||
      botId == 'bot_web_bug_nav_auditor';

  /// Reconoce presets y bots personalizados con la Skill de seguridad habilitada.
  static bool isSecurityBot(BotDefinition bot) =>
      BotSecurityAccess.isEnabled(bot);

  /// Intenta ejecutar un comando defensivo local; devuelve `null` si debe seguir al flujo normal.
  static Future<BotExecutionResult?> tryExecute({
    required BotDefinition bot,
    required String text,
  }) async {
    final trimmed = text.trim();
    final lower = trimmed.toLowerCase();
    final live = await BotLiveCaptureTool.tryExecute(bot, trimmed);
    if (live != null) return live;
    final sw = Stopwatch()..start();

    String? toolName;
    String? output;

    if (lower == 'wifi' || lower.startsWith('wifi:')) {
      toolName = 'security.wifi_audit';
      output = await BotWifiAuditTool.auditWifi();
    } else if (lower.startsWith('bugs_web:') || lower.startsWith('nav_web:')) {
      toolName = 'security.web_bug_nav_audit';
      output = await BotWebBugNavTool.auditSite(
        trimmed.substring(trimmed.indexOf(':') + 1).trim(),
      );
    } else if (lower == 'spyware' ||
        lower.startsWith('spyware:') ||
        lower == 'privacidad') {
      toolName = 'security.spyware_audit';
      output = await BotPrivacyNetTool.auditSpyware();
    } else if (lower == 'red' ||
        lower.startsWith('red:') ||
        lower.startsWith('velocidad')) {
      toolName = 'security.network_throttling';
      output = await BotPrivacyNetTool.auditNetworkThrottling();
    } else if (lower == 'diagnostico' ||
        lower.startsWith('diagnostico:') ||
        lower == 'probe') {
      toolName = 'security.capability_probe';
      output = await BotSecurityDrift.runCapabilityProbe();
    } else if (lower == 'auditoria' ||
        lower == 'auditoria:' ||
        lower == 'full_audit') {
      toolName = 'security.full_defensive_audit';
      output = await BotSecurityPlaybook.runDeviceAndNetworkAudit();
    } else if (lower == 'purple_ai' ||
        lower.startsWith('purple_ai:') ||
        lower == 'ai_lab:') {
      toolName = 'security.purple_ai_eval';
      output = await PurpleAiSecurityLab.run(bot);
    }

    if (toolName == null || output == null) return null;
    sw.stop();
    final isErr = BotSecurityReactTools.isFailureOutput(output);
    return BotExecutionResult(
      botId: bot.id,
      eventId: 'local_sec_${DateTime.now().millisecondsSinceEpoch}',
      responseMessage: output,
      executedTools: [toolName],
      isSuccess: !isErr,
      executionDurationMs: sw.elapsedMilliseconds,
      reasoningSummary: 'Herramienta defensiva local $toolName completada.',
    );
  }

  /// Delega la validación de las propuestas del modelo con la procedencia del evento.
  static Future<ToolOutcome?> tryExecuteReactCall(
    BotDefinition bot,
    ToolCall call, {
    required bool ownerInitiated,
  }) async {
    return BotSecurityReactTools.execute(
      bot,
      call,
      ownerInitiated: ownerInitiated,
    );
  }

  /// Orquesta Scope Allowlist, comandos locales, Drift y Ledger SHA-256 para el Auditor.
  static Future<BotExecutionResult> runWithGovernance({
    required BotDefinition bot,
    required String text,
    required Future<BotExecutionResult> Function() dispatchRemote,
    bool ownerInitiated = false,
    bool replayPending = false,
  }) async {
    final isSec = isSecurityBot(bot);
    if (!replayPending) {
      final file = await BotLocalFileInspection.execute(
        bot,
        text,
        ownerInitiated: ownerInitiated,
      );
      if (file != null) {
        if (!file.isSuccess) return file;
        return BotSecurityEvidenceWriter.recordAndAnnotate(
          bot,
          text,
          file,
          targetName: file.reasoningSummary,
        );
      }
      final secret = BotLocalCredentials.execute(
        bot,
        text,
        ownerInitiated: ownerInitiated,
      );
      if (secret != null) return secret;
      final osv = await BotOsvLookup.execute(
        bot,
        text,
        ownerInitiated: ownerInitiated,
      );
      if (osv != null) {
        return BotSecurityEvidenceWriter.recordLookup(bot, osv);
      }
    }
    if (BotCaptureAction.isCommand(text) && !isSec) {
      return BotExecutionResult(
        botId: bot.id,
        eventId: 'capture_denied',
        responseMessage:
            'Habilita la habilidad de seguridad para usar PCAPdroid.',
        isSuccess: false,
      );
    }
    if (isSec && !replayPending) {
      final capture = BotCaptureAction.isCommand(text);
      // El argumento de captura es un paquete Android local. El controlador
      // comprueba la operación y el permiso antes de llamar al canal nativo.
      final scopeErr = capture
          ? (ownerInitiated
                ? null
                : 'Controla la captura desde Studio o la terminal local.')
          : await BotSecurityScopeStore.instance.checkInputAgainstScope(text);
      if (scopeErr != null) {
        return BotExecutionResult(
          botId: bot.id,
          eventId: 'scope_blocked',
          responseMessage: scopeErr,
          isSuccess: false,
        );
      }
      final localRes = ownerInitiated
          ? await tryExecute(bot: bot, text: text)
          : null;
      if (localRes != null) {
        // No persiste contraseñas evaluadas ni claves generadas en el Ledger.
        if (localRes.isSuccess && !BotLocalCredentials.isSensitive(localRes)) {
          return BotSecurityEvidenceWriter.recordAndAnnotate(
            bot,
            text,
            localRes,
          );
        }
        return localRes;
      }
    }
    final res = await dispatchRemote();
    if (isSec && res.isSuccess && !BotLocalCredentials.isSensitive(res)) {
      return BotSecurityEvidenceWriter.recordAndAnnotate(bot, text, res);
    }
    return res;
  }
}
