// studio_qa_alibaba_flow_test.dart — Prueba automatizada del flujo Studio QA sobre Alibaba.
// QUÉ HACE: Valida política de paquetes, compilación de escaneo (`ScannedFlowSuite`), bloqueo
//   de campos protegidos, ejecución determinista con variables y reporte `nano.qa.report.v1`.
// CÓMO FUNCIONA: Implementa [NanoQaExtendedDriver] en memoria para auditar contratos reales
//   del motor QA sin requerir un teléfono Android conectado por ADB.
// POR QUÉ EXISTE: Provee evidencia automatizada reproducible del pipeline QA (< 199 líneas).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/features/automation/domain/scanned_flow_suite.dart';
import 'package:nanoai/features/automation/engine/testing/nano_qa_evidence.dart';
import 'package:nanoai/features/automation/engine/testing/nano_qa_report_formatter.dart';
import 'package:nanoai/features/automation/engine/testing/nano_qa_step_runner.dart';

const _alibabaPkg = 'com.alibaba.intl.android.apps.poseidon';

/// Driver en memoria compatible con [NanoQaExtendedDriver] para auditar el flujo QA real.
class _AlibabaQaTestDriver implements NanoQaExtendedDriver {
  final log = <String>[];
  bool simulateMissingText = false;

  @override
  Future<bool> openApp(String p) async { log.add('openApp:$p'); return true; }
  @override
  Future<bool> waitForPackage(String p, {int timeoutMs = 5000}) async {
    log.add('waitForPackage:$p');
    return p == _alibabaPkg;
  }
  @override
  Future<bool> waitForIdle({int timeoutMs = 1500}) async => true;
  @override
  Future<bool> delay({int timeoutMs = 1000}) async => true;
  @override
  Future<bool> openUrl(String url) async => true;
  @override
  Future<bool> tapText(String t) async { log.add('tapText:$t'); return true; }
  @override
  Future<bool> tapById(String id) async { log.add('tapById:$id'); return true; }
  @override
  Future<bool> tapAt(int x, int y) async => true;
  @override
  Future<bool> longPressAt(int x, int y, {int durationMs = 600}) async => true;
  @override
  Future<bool> typeText(String t) async { log.add('typeText:$t'); return true; }
  @override
  Future<bool> submitInput({String expectedPackage = ''}) async {
    log.add('submitInput:$expectedPackage');
    return true;
  }
  @override
  Future<bool> clearText() async => true;
  @override
  Future<bool> swipe(String d) async { log.add('swipe:$d'); return true; }
  @override
  Future<bool> pressBack() async => true;
  @override
  Future<bool> waitForVisible(String t, {int timeoutMs = 5000}) async {
    log.add('waitForVisible:$t');
    return !simulateMissingText;
  }
  @override
  Future<bool> isTextVisible(String t) async {
    log.add('assertVisible:$t');
    return !simulateMissingText;
  }
  @override
  Future<bool> isIdVisible(String id) async => true;
  @override
  Future<bool> scrollToText(String t, {String direction = 'up', int maxScrolls = 5}) async => true;
  @override
  Future<bool> closeApp(String p) async => true;
  @override
  Future<Map<String, dynamic>?> takeSnapshot() async => {'nodes': [1, 2, 3, 4]};
  @override
  Future<({Map<String, dynamic>? snapshot, String? evidencePath})> captureEvidenceSnapshot({
    String prefix = 'qa',
  }) async {
    log.add('evidence:$prefix');
    return (
      snapshot: {'nodes': [1, 2, 3, 4], 'screenshotErrorCode': 0},
      evidencePath: '/tmp/${prefix}_alibaba.png',
    );
  }
}

void main() {
  test('Alibaba no está bloqueado por política QA; bancos y gestores sí', () {
    expect(NanoQaEvidence.isLikelyProtectedPackage(_alibabaPkg), isFalse);
    expect(NanoQaEvidence.isLikelyProtectedPackage('com.example.banco.mobile'), isTrue);
    expect(NanoQaEvidence.isLikelyProtectedPackage('com.x8bit.bitwarden'), isTrue);
  });

  test('ScannedFlowSuite compila escaneo de Alibaba y bloquea passwords sin valor', () {
    final suite = ScannedFlowSuite.fromRawScan(
      name: 'Búsqueda Alibaba',
      raw: {
        'targetPackage': _alibabaPkg,
        'steps': [
          {
            'action': 'tap',
            'package': _alibabaPkg,
            'resourceId': '$_alibabaPkg:id/search_bar',
            'text': 'Buscar en Alibaba',
            'bounds': [40, 120, 960, 210],
          },
          {
            'action': 'write',
            'package': _alibabaPkg,
            'resourceId': '$_alibabaPkg:id/search_input',
            'text': 'auriculares bluetooth',
            'bounds': [40, 120, 960, 210],
          },
          {'action': 'checkpoint', 'package': _alibabaPkg, 'text': 'Resultados'},
        ],
      },
    );

    expect(suite.hasUnfilledRequiredInputs, isFalse);
    final flow = suite.toNanoFlow();
    expect(flow.steps.first.tool, 'launch_app');
    expect(flow.steps.first.selector, _alibabaPkg);
    expect(flow.goalExpectation?.expectedPackage, _alibabaPkg);
    expect(flow.goalExpectation?.visibleText, 'Resultados');

    final protectedSuite = ScannedFlowSuite.fromRawScan(
      name: 'Login Alibaba',
      raw: {
        'targetPackage': _alibabaPkg,
        'steps': [
          {
            'action': 'write',
            'package': _alibabaPkg,
            'resourceId': '$_alibabaPkg:id/password',
            'requiresInput': true,
          },
        ],
      },
    );
    expect(protectedSuite.hasUnfilledRequiredInputs, isTrue);
  });

  test('NanoQaStepRunner ejecuta flujo Alibaba con variables y genera reporte válido', () async {
    final driver = _AlibabaQaTestDriver();
    final outcome = await NanoQaStepRunner(driver).runScript(
      const [
        NanoQaStep(action: NanoQaAction.openApp, target: _alibabaPkg),
        NanoQaStep(action: NanoQaAction.waitForPackage, target: _alibabaPkg),
        NanoQaStep(action: NanoQaAction.tapById, target: '$_alibabaPkg:id/search_bar'),
        NanoQaStep(action: NanoQaAction.typeText, value: '{{producto}}'),
        NanoQaStep(action: NanoQaAction.submitInput, target: _alibabaPkg),
        NanoQaStep(action: NanoQaAction.waitForVisible, target: 'Resultados'),
        NanoQaStep(action: NanoQaAction.snapshot),
      ],
      variables: const {'producto': 'auriculares bluetooth'},
    );

    expect(outcome.allPassed, isTrue);
    expect(outcome.results.length, 7);
    expect(driver.log, contains('typeText:auriculares bluetooth'));
    expect(driver.log, contains('evidence:snapshot'));

    final rawJson = NanoQaReportFormatter.toJsonString(
      suiteName: 'Alibaba Search QA',
      allPassed: outcome.allPassed,
      results: outcome.results,
    );
    final parsed = NanoQaReportFormatter.parseImportedJson(rawJson);
    expect(parsed['suiteName'], 'Alibaba Search QA');
    expect(parsed['allPassed'], isTrue);
  });

  test('NanoQaStepRunner captura evidencia automática al fallar un assert en Alibaba', () async {
    final driver = _AlibabaQaTestDriver()..simulateMissingText = true;
    final outcome = await NanoQaStepRunner(driver).runScript(const [
      NanoQaStep(action: NanoQaAction.openApp, target: _alibabaPkg),
      NanoQaStep(action: NanoQaAction.assertVisible, target: 'Precio mayorista'),
    ]);

    expect(outcome.allPassed, isFalse);
    expect(outcome.results.last.passed, isFalse);
    expect(outcome.results.last.evidencePath, '/tmp/fail_2_alibaba.png');
  });
}
