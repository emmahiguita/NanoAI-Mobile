// nano_qa_step_runner.dart — Ejecutor determinista de scripts QA móviles y web (estilo Katalon).
//
// QUÉ HACE:
// Ejecuta secuencias auditables de pasos UI sobre apps Android o Nano Browser:
// `openApp`, `openUrl`, `tapText`, `tapById`, `typeText`, `clearText`, `swipe`,
// `back`, `waitForVisible`, `assertVisible`, `waitForPackage`, `waitForIdle`,
// `assertById`, `closeApp` y `snapshot`.
//
// CÓMO FUNCIONA:
// Recibe una lista de [NanoQaStep] y un [NanoQaDriver] (o [NanoQaExtendedDriver]),
// mide latencia real por paso y reporta éxito/fallo con traza exacta.
//
// POR QUÉ EXISTE:
// Permite correr suites QA deterministas mobile/web sin depender de LLM (< 190 líneas, SRP).
library;

import 'nano_qa_advanced_actions.dart';
import 'nano_qa_auto_wait.dart';
import 'nano_qa_driver.dart';
import 'nano_qa_http_action.dart';
import 'nano_qa_models.dart';
import 'nano_qa_relational_selector.dart';
import 'nano_qa_sensitivity_guard.dart';

export 'nano_qa_auto_wait.dart';
export 'nano_qa_driver.dart';
export 'nano_qa_models.dart';
export 'nano_qa_relational_selector.dart';
export 'nano_qa_result_judge.dart';
export 'nano_qa_sensitivity_guard.dart';

/// Ejecutor de suites QA paso a paso con reporte consolidado.
final class NanoQaStepRunner {
  const NanoQaStepRunner(this.driver);

  final NanoQaDriver driver;

  /// Ejecuta [steps] en orden con soporte de variables `{{clave}}`, `extractText`, `callSuite` y cancelación.
  Future<({bool allPassed, List<NanoQaStepResult> results})> runScript(
    List<NanoQaStep> steps, {
    bool stopOnFailure = true,
    Map<String, String> variables = const {},
    bool Function()? isCancelled,
    NanoSensitivityConfirmCallback? onConfirmSensitiveStep,
    String activePackage = '',
    int callDepth = 0,
  }) async {
    final ext = driver is NanoQaExtendedDriver ? driver as NanoQaExtendedDriver : null;
    final runtimeVars = Map<String, String>.from(variables);
    final results = <NanoQaStepResult>[];
    var allPassed = true;

    for (var i = 0; i < steps.length; i++) {
      if (isCancelled?.call() == true) {
        allPassed = false;
        results.add(
          NanoQaStepResult(
            index: i + 1,
            step: steps[i],
            passed: false,
            elapsedMs: 0,
            detail: 'Ejecución cancelada por el usuario.',
          ),
        );
        break;
      }
      final step = steps[i].resolveVariables(runtimeVars);
      if (onConfirmSensitiveStep != null) {
        final hit = NanoQaSensitivityGuard.evaluate(step, activePackage: activePackage);
        if (hit != null && !(await onConfirmSensitiveStep(step, hit))) {
          allPassed = false;
          results.add(
            NanoQaStepResult(
              index: i + 1,
              step: step,
              passed: false,
              elapsedMs: 0,
              detail: 'Bloqueado por seguridad HITL: ${hit.reason}',
            ),
          );
          if (stopOnFailure) break;
          continue;
        }
      }
      final sw = Stopwatch()..start();
      var ok = false;
      var detail = '';
      String? evidencePath;
      final defaultRetries = _autoRetryAction(step.action) ? 1 : 0;
      final maxAttempts = 1 + (step.retries > 0 ? step.retries : defaultRetries).clamp(0, 3);
      final stepBudget = Duration(milliseconds: (step.timeoutMs + 4000).clamp(5000, 35000));
      try {
        for (var attempt = 1; attempt <= maxAttempts; attempt++) {
          (ok, detail, evidencePath) = await _executeStep(
            step,
            ext,
            runtimeVars,
            callDepth,
            stopOnFailure,
            isCancelled,
          ).timeout(
            stepBudget,
            onTimeout: () => (false, 'Timeout (${stepBudget.inMilliseconds}ms) en ${step.action.name}', null),
          );
          if (ok || attempt == maxAttempts || isCancelled?.call() == true) break;
          await Future<void>.delayed(const Duration(milliseconds: 300));
        }
        if (maxAttempts > 1 && ok) detail = '$detail (reintentado)';
      } catch (e) {
        ok = false;
        detail = 'Excepción: $e';
      } finally {
        sw.stop();
      }
      if (!ok && ext != null && evidencePath == null) {
        evidencePath = (await ext.captureEvidenceSnapshot(prefix: 'fail_${i + 1}')).evidencePath;
      }
      results.add(
        NanoQaStepResult(
          index: i + 1,
          step: step,
          passed: ok,
          elapsedMs: sw.elapsedMilliseconds,
          detail: detail,
          evidencePath: evidencePath,
        ),
      );
      if (!ok) {
        allPassed = false;
        if (stopOnFailure) break;
      }
    }
    return (allPassed: allPassed, results: results);
  }

  Future<(bool, String, String?)> _executeStep(
    NanoQaStep step,
    NanoQaExtendedDriver? ext,
    Map<String, String> runtimeVars,
    int callDepth,
    bool stopOnFailure,
    bool Function()? isCancelled,
  ) async {
    if (step.action == NanoQaAction.snapshot) return NanoQaAdvancedActions.runSnapshot(driver, ext);
    final (bool ok, String detail) = switch (step.action) {
      NanoQaAction.openApp => (await driver.openApp(step.target), 'openApp(${step.target})'),
      NanoQaAction.openUrl => (await driver.openUrl(step.target), 'openUrl(${step.target})'),
      NanoQaAction.tapText => await NanoQaRelationalSelector.tapTarget(driver, ext, step.target),
      NanoQaAction.tapById => (await driver.tapById(step.target), 'tapById(${step.target})'),
      NanoQaAction.tapAt => await NanoQaAdvancedActions.runPoint(ext, 'tapAt(${step.target})', step.target, (e, x, y) => e.tapAt(x, y)),
      NanoQaAction.longPress => await NanoQaAdvancedActions.runPoint(ext, 'longPress(${step.target})', step.target, (e, x, y) => e.longPressAt(x, y, durationMs: step.timeoutMs.clamp(400, 3000))),
      NanoQaAction.typeText => (await driver.typeText(step.value), 'typeText(${step.value})'),
      NanoQaAction.submitInput => await NanoQaAdvancedActions.runExt(ext, 'submitInput(${step.target})', (e) => e.submitInput(expectedPackage: step.target)),
      NanoQaAction.clearText => (await driver.clearText(), 'clearText'),
      NanoQaAction.swipe => (await driver.swipe(step.value.isEmpty ? 'up' : step.value), 'swipe(${step.value})'),
      NanoQaAction.back => (await driver.pressBack(), 'back'),
      NanoQaAction.waitForVisible => (await driver.waitForVisible(step.target, timeoutMs: step.timeoutMs), 'waitForVisible(${step.target}, ${step.timeoutMs}ms)'),
      NanoQaAction.assertVisible => await NanoQaRelationalSelector.assertTarget(driver, step.target, expectVisible: true),
      NanoQaAction.assertNotVisible => await NanoQaRelationalSelector.assertTarget(driver, step.target, expectVisible: false),
      NanoQaAction.waitForPackage => await NanoQaAdvancedActions.runExt(ext, 'waitForPackage(${step.target})', (e) => e.waitForPackage(step.target, timeoutMs: step.timeoutMs)),
      NanoQaAction.waitForIdle => await NanoQaAutoWait.waitForIdleSmart(driver, ext, step, isCancelled: isCancelled),
      NanoQaAction.delay => await NanoQaAdvancedActions.runExt(ext, 'delay(${step.timeoutMs}ms)', (e) => e.delay(timeoutMs: step.timeoutMs)),
      NanoQaAction.assertById => await NanoQaAdvancedActions.runExt(ext, 'assertById(${step.target})', (e) => e.isIdVisible(step.target)),
      NanoQaAction.assertEquals => NanoQaAdvancedActions.assertEquals(step),
      NanoQaAction.extractText => await NanoQaAdvancedActions.extractText(step, ext, runtimeVars),
      NanoQaAction.callSuite => await NanoQaAdvancedActions.callSuite(
        step,
        depth: callDepth,
        runNested: (sub, next) => runScript(
          sub,
          stopOnFailure: stopOnFailure,
          variables: runtimeVars,
          isCancelled: isCancelled,
          callDepth: next,
        ),
      ),
      NanoQaAction.ifVisible => await NanoQaAdvancedActions.ifVisible(
        step,
        driver: driver,
        depth: callDepth,
        runNested: (sub, next) => runScript(sub, stopOnFailure: stopOnFailure, variables: runtimeVars, isCancelled: isCancelled, callDepth: next),
      ),
      NanoQaAction.httpRequest => await NanoQaHttpAction.execute(step, runtimeVars),
      NanoQaAction.scrollToText => await NanoQaAdvancedActions.runExt(ext, 'scrollToText(${step.target})', (e) => e.scrollToText(step.target, direction: step.value.isEmpty ? 'up' : step.value)),
      NanoQaAction.closeApp => (await driver.closeApp(step.target), 'closeApp(${step.target})'),
      NanoQaAction.snapshot => (true, ''),
    };
    return (ok, detail, null);
  }

  bool _autoRetryAction(NanoQaAction action) =>
      action == NanoQaAction.tapText ||
      action == NanoQaAction.tapById ||
      action == NanoQaAction.typeText ||
      action == NanoQaAction.waitForVisible;
}
