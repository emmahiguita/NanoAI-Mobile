// nano_qa_result_judge.dart — Juez estricto de 3 estados, oráculos deterministas y traza events.jsonl (estilo SoloPi).
//
// QUÉ HACE:
// Separa la ejecución de pasos del veredicto final de QA (`passed` / `failed` / `notTested`),
// evalúa oráculos textuales deterministas (`equals`, `contains`, `matches`, `absent`) y genera
// una traza auditable append-only en formato JSON Lines (`events.jsonl`).
//
// CÓMO FUNCIONA:
// Inspecciona los [NanoQaStepResult] producidos por [NanoQaStepRunner], contabiliza cuántas
// aserciones verificables se ejecutaron y evita marcar como PASS corridas vacías o sin oráculos
// cuando se exige verificación estricta (`requireAssertion: true`).
//
// POR QUÉ EXISTE:
// Elimina falsos positivos en pruebas automatizadas on-device siguiendo el patrón Result Judge
// de SoloPi, manteniendo `< 200` líneas por archivo (SRP).
library;

import 'dart:convert';

import 'nano_qa_models.dart';

/// Veredicto estricto de 3 estados para una corrida QA.
enum NanoQaVerdict {
  passed('passed', 'APROBADO (PASS)'),
  failed('failed', 'FALLIDO (FAIL)'),
  notTested('not_tested', 'NO VERIFICADO (NOT_TESTED)');

  const NanoQaVerdict(this.wireValue, this.label);
  final String wireValue;
  final String label;
}

/// Resultado consolidado emitido por [NanoQaResultJudge].
final class NanoQaJudgment {
  const NanoQaJudgment({
    required this.verdict,
    required this.totalSteps,
    required this.passedSteps,
    required this.failedSteps,
    required this.assertionCount,
    required this.passedAssertions,
    required this.totalElapsedMs,
    required this.reason,
  });

  final NanoQaVerdict verdict;
  final int totalSteps;
  final int passedSteps;
  final int failedSteps;
  final int assertionCount;
  final int passedAssertions;
  final int totalElapsedMs;
  final String reason;
}

/// Juez determinista y generador de traza `events.jsonl` para Estudio QA.
abstract final class NanoQaResultJudge {
  static const Set<NanoQaAction> _assertionActions = {
    NanoQaAction.assertVisible,
    NanoQaAction.assertNotVisible,
    NanoQaAction.assertById,
    NanoQaAction.assertEquals,
    NanoQaAction.httpRequest,
    NanoQaAction.snapshot,
  };

  /// Emite un [NanoQaJudgment] de 3 estados a partir de [results].
  /// Si [requireAssertion] es `true` y no hubo pasos de verificación, devuelve [NanoQaVerdict.notTested].
  static NanoQaJudgment evaluate(
    List<NanoQaStepResult> results, {
    bool requireAssertion = false,
  }) {
    final total = results.length;
    final passedSteps = results.where((r) => r.passed).length;
    final failedSteps = total - passedSteps;
    final totalMs = results.fold<int>(0, (acc, r) => acc + r.elapsedMs);
    final assertions = results.where((r) => _assertionActions.contains(r.step.action)).toList();
    final passedAssertions = assertions.where((r) => r.passed).length;

    if (total == 0) {
      return const NanoQaJudgment(
        verdict: NanoQaVerdict.notTested,
        totalSteps: 0,
        passedSteps: 0,
        failedSteps: 0,
        assertionCount: 0,
        passedAssertions: 0,
        totalElapsedMs: 0,
        reason: 'Sin pasos ejecutados.',
      );
    }
    if (failedSteps > 0) {
      final firstFail = results.firstWhere((r) => !r.passed);
      return NanoQaJudgment(
        verdict: NanoQaVerdict.failed,
        totalSteps: total,
        passedSteps: passedSteps,
        failedSteps: failedSteps,
        assertionCount: assertions.length,
        passedAssertions: passedAssertions,
        totalElapsedMs: totalMs,
        reason: 'Fallo en paso ${firstFail.index} (${firstFail.step.action.name}): ${firstFail.detail}',
      );
    }
    if (requireAssertion && assertions.isEmpty) {
      return NanoQaJudgment(
        verdict: NanoQaVerdict.notTested,
        totalSteps: total,
        passedSteps: passedSteps,
        failedSteps: 0,
        assertionCount: 0,
        passedAssertions: 0,
        totalElapsedMs: totalMs,
        reason: 'Todos los pasos corrieron, pero no hubo aserciones explícitas para certificar PASS.',
      );
    }
    return NanoQaJudgment(
      verdict: NanoQaVerdict.passed,
      totalSteps: total,
      passedSteps: passedSteps,
      failedSteps: 0,
      assertionCount: assertions.length,
      passedAssertions: passedAssertions,
      totalElapsedMs: totalMs,
      reason: 'Suite verificada ($passedSteps/$total pasos, $passedAssertions aserciones OK).',
    );
  }

  /// Evalúa un oráculo textual determinista (`equals`, `contains`, `matches`, `absent`).
  static bool evaluateOracle({
    required String observed,
    required String expected,
    String mode = 'contains',
  }) {
    final obs = observed.trim();
    final exp = expected.trim();
    return switch (mode.trim().toLowerCase()) {
      'equals' => obs == exp,
      'matches' => exp.isNotEmpty && RegExp(exp, caseSensitive: false).hasMatch(obs),
      'absent' => exp.isNotEmpty && !obs.toLowerCase().contains(exp.toLowerCase()),
      _ => exp.isNotEmpty && obs.toLowerCase().contains(exp.toLowerCase()),
    };
  }

  /// Serializa una corrida completa a formato append-only `events.jsonl` (una línea JSON por evento).
  static String toEventsJsonl({
    required String suiteName,
    required List<NanoQaStepResult> results,
    bool requireAssertion = false,
    DateTime? timestamp,
  }) {
    final ts = (timestamp ?? DateTime.now()).toIso8601String();
    final judgment = evaluate(results, requireAssertion: requireAssertion);
    final lines = <String>[
      jsonEncode({
        'event': 'run_start',
        'schema': 'nano.qa.events.v1',
        'suite': suiteName,
        'timestamp': ts,
        'plannedSteps': results.length,
      }),
    ];
    for (final r in results) {
      lines.add(
        jsonEncode({
          'event': 'step_result',
          'index': r.index,
          'action': r.step.action.name,
          'target': r.step.target,
          'value': r.step.value,
          'passed': r.passed,
          'elapsedMs': r.elapsedMs,
          'detail': r.detail,
          if (r.evidencePath != null) 'evidencePath': r.evidencePath,
        }),
      );
    }
    lines.add(
      jsonEncode({
        'event': 'run_verdict',
        'suite': suiteName,
        'verdict': judgment.verdict.wireValue,
        'passedSteps': judgment.passedSteps,
        'failedSteps': judgment.failedSteps,
        'assertionCount': judgment.assertionCount,
        'totalElapsedMs': judgment.totalElapsedMs,
        'reason': judgment.reason,
      }),
    );
    return lines.join('\n');
  }
}
