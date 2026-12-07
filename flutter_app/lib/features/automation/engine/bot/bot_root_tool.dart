// bot_root_tool.dart — Comandos del backend root tipado (solo sideload).
// QUÉ HACE: Resuelve `root:estado`, `root:vecinos` y `root:interfaces`.
// CÓMO FUNCIONA: Delega en RootBackend; nunca ejecuta un comando arbitrario.
// POR QUÉ EXISTE: Da el tercer nivel de privilegio al bot sin mezclarlo con Shizuku.
library;

import '../../../../core/services/root_backend.dart';
import '../../domain/bot/bot_definition.dart';
import 'bot_execution_result.dart';

/// Despachador de comandos root tipados para el bot Auditor.
abstract final class BotRootTool {
  /// Ejecuta un comando `root:*`; null si el texto no aplica.
  static Future<BotExecutionResult?> tryExecute(
    BotDefinition bot,
    String text,
  ) async {
    final lower = text.trim().toLowerCase();
    if (!lower.startsWith('root:')) return null;
    final arg = text.substring(text.indexOf(':') + 1).trim().toLowerCase();
    final sw = Stopwatch()..start();
    String tool;
    String out;
    if (arg == 'estado' || arg == 'status') {
      tool = 'security.root_status';
      out = await RootBackend.report();
    } else if (arg == 'vecinos' || arg == 'neighbors') {
      tool = 'security.root_neighbors';
      out = await RootBackend.neighbors();
    } else if (arg == 'interfaces' || arg == 'ifaces') {
      tool = 'security.root_interfaces';
      out = await RootBackend.interfaces();
    } else {
      return null;
    }
    sw.stop();
    return BotExecutionResult(
      botId: bot.id,
      eventId: 'root_${DateTime.now().millisecondsSinceEpoch}',
      responseMessage: out,
      executedTools: [tool],
      isSuccess: !out.startsWith('[root]'),
      executionDurationMs: sw.elapsedMilliseconds,
      reasoningSummary: 'Backend root $tool',
    );
  }
}
