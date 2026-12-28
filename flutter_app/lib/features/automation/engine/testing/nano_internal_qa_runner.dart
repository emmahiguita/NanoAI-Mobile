// nano_internal_qa_runner.dart — Orquestador de pruebas QA internas en Estudio QA.
//
// QUÉ HACE:
// Coordina la ejecución de suites integradas para WhatsApp Web, Bot Studio, MCP y Skills,
// y Búho AI, registra el resultado en historial/actividad y reabre [Estudio QA].
//
// CÓMO FUNCIONA:
// Cierra temporalmente la hoja modal, captura [ProviderContainer] del navegador raíz,
// delega las comprobaciones reales a `nano_internal_qa_probes.dart` y devuelve el informe.
//
// POR QUÉ EXISTE:
// Separa la orquestación de las sondas individuales manteniendo archivos < 150 líneas (SRP).
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/router/app_router.dart';
import '../../ledger/automation_activity_event.dart';
import '../../ledger/automation_activity_store.dart';
import 'nano_internal_qa_probes.dart';
import 'nano_qa_builtin_suites.dart';
import 'nano_qa_history_store.dart';
import 'nano_qa_step_runner.dart';

typedef NanoQaReopenCallback = Future<void> Function(
  BuildContext ctx,
  String suiteName,
  bool allPassed,
  List<NanoQaStepResult> results,
);

abstract final class NanoInternalQaRunner {
  /// Ejecuta la suite interna [suiteName] y reabre Estudio QA con resultados medidos.
  static Future<void> run(
    BuildContext dialogContext, {
    required String suiteName,
    required NanoQaReopenCallback reopenReport,
  }) async {
    final steps = NanoQaBuiltinSuites.all
        .firstWhere((s) => s.suiteName == suiteName)
        .steps;
    Navigator.of(dialogContext).pop();
    await Future<void>.delayed(const Duration(milliseconds: 220));
    final rootCtx = AppRouter.rootNavigatorKey.currentContext;
    if (rootCtx == null || !rootCtx.mounted) return;
    final container = ProviderScope.containerOf(rootCtx, listen: false);

    final results = switch (suiteName) {
      NanoQaBuiltinSuites.whatsappWebName => await runWhatsAppWebQa(steps),
      NanoQaBuiltinSuites.botStudioName => await runRouteQaSuite(
        steps,
        route: '/automation/bot-studio',
        precheck: () => checkBotStudioQa(container),
      ),
      NanoQaBuiltinSuites.mcpSkillsName => await runRouteQaSuite(
        steps,
        route: '/automation/skills-mcp',
        precheck: () => checkMcpQa(container),
      ),
      NanoQaBuiltinSuites.buhoAiName => await runBuhoAiQa(steps),
      _ => const <NanoQaStepResult>[],
    };

    final allPassed = results.isNotEmpty && results.every((r) => r.passed);
    final passedCount = results.where((r) => r.passed).length;
    final totalMs = results.fold<int>(0, (acc, r) => acc + r.elapsedMs);
    await NanoQaHistoryStore.record(
      suiteName: suiteName,
      allPassed: allPassed,
      passedCount: passedCount,
      totalCount: results.length,
      totalMs: totalMs,
    );
    await AutomationActivityStore.instance.append(
      AutomationActivityEvent(
        runId: 'qa_${DateTime.now().millisecondsSinceEpoch}',
        route: 'qa/internal',
        state: allPassed ? 'pass' : 'fail',
        detail: '$suiteName ($passedCount/${results.length}) en ${totalMs}ms',
        packageName: 'dev.nanoai.mobile',
        atMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    final reopenCtx = AppRouter.rootNavigatorKey.currentContext;
    if (reopenCtx != null && reopenCtx.mounted) {
      await reopenReport(reopenCtx, suiteName, allPassed, results);
    }
  }
}
