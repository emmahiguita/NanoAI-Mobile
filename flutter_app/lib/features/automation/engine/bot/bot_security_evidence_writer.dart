import '../../application/bot/bot_security_scope_store.dart';
import '../../domain/bot/bot_definition.dart';
import 'bot_execution_result.dart';
import 'bot_security_drift.dart';
import 'bot_security_report_pdf.dart';

/// Registra el resultado autorizado y compara su huella con las anteriores.
abstract final class BotSecurityEvidenceWriter {
  /// Guarda la huella de una consulta completada sin puntuar la seguridad del paquete.
  static Future<BotExecutionResult> recordLookup(
    BotDefinition bot,
    BotExecutionResult result,
  ) async {
    if (result.isSuccess) {
      await BotSecurityScopeStore.instance.recordEvidence(
        botName: bot.name,
        target: result.responseMessage.split('\n').first,
        tools: result.executedTools.join(', '),
        grade: 'N/A',
        output: result.responseMessage,
      );
    }
    return result;
  }

  /// Persiste evidencia no sensible y añade comparación con el hallazgo previo.
  static Future<BotExecutionResult> recordAndAnnotate(
    BotDefinition bot,
    String text,
    BotExecutionResult res, {
    String? targetName,
  }) async {
    final target =
        targetName ?? BotSecurityScopeStore.extractTargetHost(text) ?? 'local';
    final assessment = BotSecurityReportPdf.assess(res.responseMessage);
    final previous = await BotSecurityScopeStore.instance.listEvidence();
    final drift = BotSecurityDrift.summarizeDrift(
      target: target,
      newGrade: assessment.grade,
      newSha256: assessment.sha256Hex,
      previousEntries: previous,
    );
    await BotSecurityScopeStore.instance.recordEvidence(
      botName: bot.name,
      target: target,
      tools: res.executedTools.join(', '),
      grade: assessment.grade,
      output: res.responseMessage,
    );
    if (drift == null) return res;
    return BotExecutionResult(
      botId: res.botId,
      eventId: res.eventId,
      responseMessage: '$drift\n\n${res.responseMessage}',
      executedTools: res.executedTools,
      toolOutcomes: res.toolOutcomes,
      isSuccess: res.isSuccess,
      executionDurationMs: res.executionDurationMs,
      reasoningSummary: res.reasoningSummary,
    );
  }
}
