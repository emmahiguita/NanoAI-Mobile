import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/features/automation/engine/testing/nano_qa_script_parser.dart';
import 'package:nanoai/features/automation/engine/testing/nano_qa_step_runner.dart';

class _FakeQaDriver implements NanoQaDriver {
  final log = <String>[];
  bool failAssert = false;

  @override
  Future<bool> openApp(String appOrPackage) async {
    log.add('open:$appOrPackage');
    return true;
  }

  @override
  Future<bool> openUrl(String url) async {
    log.add('url:$url');
    return true;
  }

  @override
  Future<bool> tapText(String text) async {
    log.add('tap:$text');
    return true;
  }

  @override
  Future<bool> tapById(String resourceId) async {
    log.add('tapId:$resourceId');
    return true;
  }

  @override
  Future<bool> typeText(String text) async {
    log.add('type:$text');
    return true;
  }

  @override
  Future<bool> clearText() async {
    log.add('clear');
    return true;
  }

  @override
  Future<bool> swipe(String direction) async {
    log.add('swipe:$direction');
    return true;
  }

  @override
  Future<bool> pressBack() async {
    log.add('back');
    return true;
  }

  @override
  Future<bool> waitForVisible(String text, {int timeoutMs = 5000}) async {
    log.add('wait:$text:$timeoutMs');
    return !failAssert;
  }

  @override
  Future<bool> isTextVisible(String text) async {
    log.add('assert:$text');
    return !failAssert;
  }

  @override
  Future<bool> closeApp(String appOrPackage) async {
    log.add('close:$appOrPackage');
    return true;
  }

  @override
  Future<Map<String, dynamic>?> takeSnapshot() async {
    log.add('snapshot');
    return {'nodes': [1, 2, 3]};
  }
}

void main() {
  test('NanoQaStepRunner ejecuta script mobile + web completo', () async {
    final driver = _FakeQaDriver();
    final runner = NanoQaStepRunner(driver);
    final outcome = await runner.runScript(const [
      NanoQaStep(action: NanoQaAction.openApp, target: 'dev.nanoai.mobile'),
      NanoQaStep(action: NanoQaAction.openUrl, target: 'https://m.youtube.com'),
      NanoQaStep(action: NanoQaAction.waitForVisible, target: 'YouTube', timeoutMs: 3000),
      NanoQaStep(action: NanoQaAction.tapById, target: 'search_btn'),
      NanoQaStep(action: NanoQaAction.typeText, value: 'prueba'),
      NanoQaStep(action: NanoQaAction.clearText),
      NanoQaStep(action: NanoQaAction.swipe, value: 'up'),
      NanoQaStep(action: NanoQaAction.assertVisible, target: 'Inicio'),
      NanoQaStep(action: NanoQaAction.snapshot),
      NanoQaStep(action: NanoQaAction.back),
      NanoQaStep(action: NanoQaAction.closeApp, target: 'dev.nanoai.mobile'),
    ]);

    expect(outcome.allPassed, isTrue);
    expect(outcome.results.length, 11);
    expect(driver.log, [
      'open:dev.nanoai.mobile',
      'url:https://m.youtube.com',
      'wait:YouTube:3000',
      'tapId:search_btn',
      'type:prueba',
      'clear',
      'swipe:up',
      'assert:Inicio',
      'snapshot',
      'back',
      'close:dev.nanoai.mobile',
    ]);
  });

  test('NanoQaScriptParser parsea script JSON ejecutable', () {
    const raw = '''
    {
      "suiteName": "Web + Mobile QA",
      "steps": [
        {"action": "openUrl", "target": "https://example.com"},
        {"action": "waitForVisible", "target": "Example Domain", "timeoutMs": 4000}
      ]
    }
    ''';
    final parsed = NanoQaScriptParser.parse(raw);
    expect(parsed.suiteName, 'Web + Mobile QA');
    expect(parsed.steps.length, 2);
    expect(parsed.steps.first.action, NanoQaAction.openUrl);
    expect(parsed.steps.last.timeoutMs, 4000);
  });

  test('NanoQaStepRunner detiene ejecución al primer fallo cuando stopOnFailure=true', () async {
    final driver = _FakeQaDriver()..failAssert = true;
    final runner = NanoQaStepRunner(driver);
    final outcome = await runner.runScript(const [
      NanoQaStep(action: NanoQaAction.openApp, target: 'app'),
      NanoQaStep(action: NanoQaAction.assertVisible, target: 'NoExiste'),
      NanoQaStep(action: NanoQaAction.closeApp, target: 'app'),
    ]);

    expect(outcome.allPassed, isFalse);
    expect(outcome.results.length, 2);
    expect(outcome.results.last.passed, isFalse);
  });
}
