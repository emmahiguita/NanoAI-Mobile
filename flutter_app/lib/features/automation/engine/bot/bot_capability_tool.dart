// bot_capability_tool.dart — Matriz de capacidades de seguridad por backend.
// QUÉ HACE: Resuelve `capacidades` / `backend` / `seguridad:capacidades` en el bot.
// CÓMO FUNCIONA: Delega en SecurityBackends.detect() y su reporte legible.
// POR QUÉ EXISTE: Evita que el bot prometa capturas o privilegios inexistentes.
library;

import '../../../../core/services/security_backends.dart';
import '../../domain/bot/bot_definition.dart';
import 'bot_execution_result.dart';

/// Despachador de la matriz de capacidades para el bot Auditor.
abstract final class BotCapabilityTool {
  /// Ejecuta la matriz si el texto coincide; null en caso contrario.
  static Future<BotExecutionResult?> tryExecute(
    BotDefinition bot,
    String text,
  ) async {
    final lower = text.trim().toLowerCase();
    if (!(lower == 'capacidades' ||
        lower == 'backend' ||
        lower == 'seguridad:capacidades' ||
        lower == 'security:capabilities')) {
      return null;
    }
    final sw = Stopwatch()..start();
    final out = await SecurityBackends.report();
    sw.stop();
    return BotExecutionResult(
      botId: bot.id,
      eventId: 'caps_${DateTime.now().millisecondsSinceEpoch}',
      responseMessage: out,
      executedTools: const ['security.capability_matrix'],
      isSuccess: !out.startsWith('[caps] Error'),
      executionDurationMs: sw.elapsedMilliseconds,
      reasoningSummary: 'Matriz de capacidades de seguridad',
    );
  }
}
