import 'package:flutter_test/flutter_test.dart';
import 'package:nanoai/features/automation/engine/testing/nano_qa_script_generator.dart';
import 'package:nanoai/features/automation/engine/testing/nano_qa_script_parser.dart';
import 'package:nanoai/features/automation/engine/testing/nano_qa_step_runner.dart';

void main() {
  test('NanoQaScriptGenerator genera script JSON válido desde snapshot real', () {
    final snapshot = {
      'packageName': 'com.example.shop',
      'nodes': [
        {
          'text': 'Bienvenido',
          'clickable': false,
          'supportsSetText': false,
          'viewIdResourceName': '',
        },
        {
          'text': '',
          'contentDescription': 'Buscar producto',
          'clickable': true,
          'supportsSetText': true,
          'viewIdResourceName': 'com.example.shop:id/search_input',
        },
        {
          'text': 'Agregar',
          'clickable': true,
          'supportsSetText': false,
          'viewIdResourceName': 'com.example.shop:id/add_btn',
        },
      ],
    };

    final steps = NanoQaScriptGenerator.fromSnapshot(snapshot);
    final rawJson = NanoQaScriptGenerator.toScriptJson(
      suiteName: 'Shop Smoke',
      steps: steps,
    );
    final parsed = NanoQaScriptParser.parse(rawJson);

    expect(parsed.suiteName, 'Shop Smoke');
    expect(parsed.steps.first.action, NanoQaAction.openApp);
    expect(parsed.steps.first.target, 'com.example.shop');
    expect(parsed.steps.any((s) => s.action == NanoQaAction.waitForVisible), isTrue);
    expect(parsed.steps.any((s) => s.action == NanoQaAction.typeText), isTrue);
    expect(parsed.steps.any((s) => s.action == NanoQaAction.clearText), isTrue);
    expect(
      parsed.steps.any(
        (s) => s.action == NanoQaAction.tapById && s.target == 'com.example.shop:id/add_btn',
      ),
      isTrue,
    );
    expect(parsed.steps.last.action, NanoQaAction.snapshot);
  });
}
