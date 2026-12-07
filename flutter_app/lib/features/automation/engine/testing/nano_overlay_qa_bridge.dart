// nano_overlay_qa_bridge.dart — Puente QA en vivo para la burbuja flotante y visor QA.
//
// QUÉ HACE:
// Permite escanear la aplicación activa en primer plano (`scanCurrentApp`),
// re-ejecutar la última suite guardada (`runLastSuite`) desde la superficie flotante
// (`NanoExternalSurface` / `NanoOverlayRuntime`) y correr suites Web (`openUrl`)
// cerrando temporalmente el modal `Informe QA` para no tapar `/browser`.
//
// CÓMO FUNCIONA:
// Espera el cierre visual del panel flotante antes de leer `agentDumpSnapshot`,
// persiste el script en [NanoQaSuiteStore] y registra trazas en [AutomationActivityStore].
//
// POR QUÉ EXISTE:
// Habilita pruebas QA rápidas encima de apps externas sin duplicar lógica (< 140 líneas, SRP).
library;

import 'package:flutter/widgets.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/services/nano_runtime_api.dart';
import '../../ledger/automation_activity_event.dart';
import '../../ledger/automation_activity_store.dart';
import 'nano_accessibility_qa_driver.dart';
import 'nano_qa_evidence.dart';
import 'nano_qa_history_store.dart';
import 'nano_qa_script_generator.dart';
import 'nano_qa_step_runner.dart';
import 'nano_qa_suite_store.dart';

abstract final class NanoOverlayQaBridge {
  /// Escanea la ventana activa tras [settleDelay], guarda la suite y devuelve resumen.
  static Future<({
    bool ok,
    bool needsAccessibility,
    String suiteName,
    List<NanoQaStep> steps,
    String message,
  })> scanCurrentApp({
    Duration settleDelay = const Duration(milliseconds: 500),
  }) async {
    await Future<void>.delayed(settleDelay);
    final rawSnap = await NanoRuntimeApi.instance.agentDumpSnapshot();
    if (rawSnap == null) {
      return (
        ok: false,
        needsAccessibility: true,
        suiteName: '',
        steps: const <NanoQaStep>[],
        message: 'Activa Accesibilidad de NanoAI para escanear la pantalla.',
      );
    }
    final snap = Map<String, dynamic>.from(rawSnap);
    final pkg = (snap['package'] ?? snap['packageName'] ?? 'app_actual').toString();
    if (NanoQaEvidence.isLikelyProtectedPackage(pkg)) {
      return (
        ok: false,
        needsAccessibility: false,
        suiteName: '',
        steps: const <NanoQaStep>[],
        message: 'La app $pkg bloquea Accesibilidad por política de seguridad.',
      );
    }
    final steps = NanoQaScriptGenerator.fromSnapshot(snap);
    final suiteName = 'Auto_$pkg';
    await NanoQaSuiteStore.save(suiteName: suiteName, steps: steps);
    await _logEvent('qa/scan_current', 'ok', '$suiteName (${steps.length} pasos)', pkg);
    return (
      ok: true,
      needsAccessibility: false,
      suiteName: suiteName,
      steps: steps,
      message: 'Suite $suiteName lista (${steps.length} pasos).',
    );
  }

  /// Devuelve los nombres de todos los scripts guardados en la biblioteca QA.
  static Future<List<String>> listSavedSuiteNames() async =>
      [for (final s in await NanoQaSuiteStore.listAll()) s.suiteName];

  /// Ejecuta por nombre cualquier script guardado desde la burbuja flotante con cancelación.
  static Future<({bool ok, String message})> runSuiteByName(
    String suiteName, {
    Duration settleDelay = const Duration(milliseconds: 400),
    Map<String, String> variables = const {},
    bool Function()? isCancelled,
  }) async {
    final driver = NanoAccessibilityQaDriver();
    if (!await driver.isServiceConnected()) {
      return (ok: false, message: 'Activa Accesibilidad de NanoAI antes de ejecutar QA.');
    }
    final all = await NanoQaSuiteStore.listAll();
    final match = all.cast<NanoQaSavedSuite?>().firstWhere(
      (s) => s?.suiteName == suiteName,
      orElse: () => null,
    );
    if (match == null || match.steps.isEmpty) {
      return (ok: false, message: 'No se encontró el script "$suiteName".');
    }
    await Future<void>.delayed(settleDelay);
    final outcome = await NanoQaStepRunner(driver).runScript(
      match.steps,
      variables: variables,
      isCancelled: isCancelled,
    );
    final passed = outcome.results.where((r) => r.passed).length;
    final totalMs = outcome.results.fold<int>(0, (acc, r) => acc + r.elapsedMs);
    await NanoQaHistoryStore.record(
      suiteName: match.suiteName,
      allPassed: outcome.allPassed,
      passedCount: passed,
      totalCount: outcome.results.length,
      totalMs: totalMs,
    );
    final msg =
        'QA ${match.suiteName}: ${outcome.allPassed ? "PASS" : "FAIL"} ($passed/${outcome.results.length} pasos).';
    await _logEvent('qa/run_named', outcome.allPassed ? 'pass' : 'fail', msg, match.suiteName);
    return (ok: outcome.allPassed, message: msg);
  }

  /// Ejecuta la última suite QA almacenada en [NanoQaSuiteStore] desde el overlay.
  static Future<({bool ok, String message})> runLastSuite({
    Duration settleDelay = const Duration(milliseconds: 400),
  }) async {
    final last = await NanoQaSuiteStore.loadLast();
    if (last == null || last.steps.isEmpty) {
      return (ok: false, message: 'Aún no hay suite QA guardada. Toca "Escanear QA" primero.');
    }
    return runSuiteByName(last.suiteName, settleDelay: settleDelay);
  }

  /// Cierra el modal QA actual para dejar libre `/browser`, corre [steps] y reabre el informe.
  static Future<void> runOverInternalBrowser(
    BuildContext dialogContext, {
    required String suiteName,
    required List<NanoQaStep> steps,
    required NanoAccessibilityQaDriver driver,
    required Future<void> Function(
      BuildContext ctx,
      String suiteName,
      bool allPassed,
      List<NanoQaStepResult> results,
    ) reopenReport,
  }) async {
    Navigator.of(dialogContext).pop();
    await Future<void>.delayed(const Duration(milliseconds: 450));
    final outcome = await NanoQaStepRunner(driver).runScript(steps);
    final rootCtx = AppRouter.rootNavigatorKey.currentContext;
    if (rootCtx != null && rootCtx.mounted) {
      await reopenReport(rootCtx, suiteName, outcome.allPassed, outcome.results);
    }
  }

  static Future<void> _logEvent(String route, String state, String detail, String pkg) =>
      AutomationActivityStore.instance.append(
        AutomationActivityEvent(
          runId: 'qa_${DateTime.now().millisecondsSinceEpoch}',
          route: route,
          state: state,
          detail: detail,
          packageName: pkg,
          atMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
}
