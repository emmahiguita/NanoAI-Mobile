import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/features/automation/engine/testing/nano_qa_report_formatter.dart';
import 'package:nanoai/features/automation/engine/testing/nano_qa_step_runner.dart';

void main() {
  const sample = [
    NanoQaStepResult(
      index: 1,
      step: NanoQaStep(action: NanoQaAction.openApp, target: 'dev.nanoai.mobile'),
      passed: true,
      elapsedMs: 120,
      detail: 'openApp(dev.nanoai.mobile)',
    ),
    NanoQaStepResult(
      index: 2,
      step: NanoQaStep(action: NanoQaAction.clearText),
      passed: false,
      elapsedMs: 45,
      detail: 'clearText',
    ),
  ];

  test('NanoQaReportFormatter genera Markdown ejecutivo con tabla paso a paso', () {
    final md = NanoQaReportFormatter.toMarkdown(
      suiteName: 'Smoke Test Nano',
      allPassed: false,
      results: sample,
      timestamp: DateTime.utc(2026, 11, 24),
    );
    expect(md, contains('# Informe QA — Smoke Test Nano'));
    expect(md, contains('FALLIDO (FAIL)'));
    expect(md, contains('1 / 2'));
    expect(md, contains('| 1 | `openApp` | PASS | 120 ms |'));
    expect(md, contains('| 2 | `clearText` | FAIL | 45 ms |'));
  });

  test('NanoQaReportFormatter exporta e importa JSON válido nano.qa.report.v1', () {
    final jsonStr = NanoQaReportFormatter.toJsonString(
      suiteName: 'Smoke Test Nano',
      allPassed: false,
      results: sample,
    );
    final parsed = NanoQaReportFormatter.parseImportedJson(jsonStr);
    expect(parsed['suiteName'], 'Smoke Test Nano');
    expect(parsed['passedSteps'], 1);
    expect((parsed['results'] as List).length, 2);
  });
}
