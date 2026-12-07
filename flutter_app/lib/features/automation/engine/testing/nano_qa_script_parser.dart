// nano_qa_script_parser.dart — Parser de scripts QA ejecutables en JSON (`nano.qa.script.v1`).
//
// QUÉ HACE:
// Convierte un JSON de suite QA (con objeto raíz `steps` o lista directa de pasos)
// en una lista tipada de [NanoQaStep] lista para ejecutar con [NanoQaStepRunner].
//
// CÓMO FUNCIONA:
// Valida cada objeto de paso y asigna valores por defecto seguros (`timeoutMs: 5000`).
//
// POR QUÉ EXISTE:
// Permite importar y ejecutar scripts QA externos desde la UI sin editar código (< 65 líneas).
library;

import 'dart:convert';

import 'nano_qa_step_runner.dart';

abstract final class NanoQaScriptParser {
  /// Parsea un script QA en JSON y devuelve `(suiteName, steps)`.
  static ({String suiteName, List<NanoQaStep> steps}) parse(String rawJson) {
    final decoded = jsonDecode(rawJson);
    final String suiteName;
    final List<dynamic> rawSteps;
    if (decoded is Map<String, dynamic> && decoded['steps'] is List) {
      suiteName = (decoded['suiteName'] ?? 'Script QA').toString();
      rawSteps = decoded['steps'] as List<dynamic>;
    } else if (decoded is List) {
      suiteName = 'Script QA';
      rawSteps = decoded;
    } else {
      throw const FormatException('El script QA debe contener una lista "steps".');
    }

    final steps = <NanoQaStep>[];
    for (final item in rawSteps.whereType<Map>()) {
      final actionName = (item['action'] ?? '').toString().trim();
      final action = NanoQaAction.values.firstWhere(
        (a) => a.name == actionName,
        orElse: () => throw FormatException('Acción QA desconocida: "$actionName"'),
      );
      steps.add(
        NanoQaStep(
          action: action,
          target: (item['target'] ?? '').toString(),
          value: (item['value'] ?? '').toString(),
          timeoutMs: (item['timeoutMs'] as num?)?.toInt() ?? 5000,
          retries: ((item['retries'] as num?)?.toInt() ?? 0).clamp(0, 3),
          description: (item['description'] ?? '').toString(),
        ),
      );
    }
    if (steps.isEmpty) {
      throw const FormatException('El script QA no contiene pasos.');
    }
    return (suiteName: suiteName, steps: steps);
  }
}
