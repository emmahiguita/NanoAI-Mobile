// nano_qa_models.dart — Contratos de datos inmutables del motor QA determinista.
//
// QUÉ HACE:
// Define el catálogo de acciones [NanoQaAction], el modelo de paso [NanoQaStep] y el
// resultado auditable [NanoQaStepResult] con tiempo medido y evidencia PNG opcional.
//
// CÓMO FUNCIONA:
// Es re-exportado por `nano_qa_step_runner.dart` para conservar 100% de compatibilidad
// con todos los consumidores existentes sin romper importaciones.
//
// POR QUÉ EXISTE:
// Mantiene `nano_qa_step_runner.dart` por debajo de 200 líneas aplicando SRP.
library;

/// Acciones deterministas reales ejecutables sobre apps Android y Nano Browser.
enum NanoQaAction {
  openApp,
  openUrl,
  tapText,
  tapById,
  tapAt,
  longPress,
  typeText,
  submitInput,
  clearText,
  swipe,
  back,
  waitForVisible,
  assertVisible,
  assertNotVisible,
  waitForPackage,
  waitForIdle,
  delay,
  assertById,
  assertEquals,
  extractText,
  callSuite,
  ifVisible,
  httpRequest,
  scrollToText,
  closeApp,
  snapshot,
}

/// Paso individual dentro de un script QA auditable.
final class NanoQaStep {
  const NanoQaStep({
    required this.action,
    this.target = '',
    this.value = '',
    this.timeoutMs = 5000,
    this.retries = 0,
    this.description = '',
  });

  final NanoQaAction action;
  final String target;
  final String value;
  final int timeoutMs;
  final int retries;
  final String description;

  /// Reemplaza placeholders `{{clave}}` en [target] y [value] usando [vars].
  NanoQaStep resolveVariables(Map<String, String> vars) {
    if (vars.isEmpty) return this;
    String sub(String raw) {
      var out = raw;
      for (final entry in vars.entries) {
        out = out.replaceAll('{{${entry.key}}}', entry.value);
      }
      return out;
    }
    return NanoQaStep(
      action: action,
      target: sub(target),
      value: sub(value),
      timeoutMs: timeoutMs,
      retries: retries,
      description: description,
    );
  }

  /// Extrae todos los nombres de placeholders `{{clave}}` usados en [steps].
  static List<String> extractVariableNames(List<NanoQaStep> steps) {
    final re = RegExp(r'\{\{\s*([a-zA-Z0-9_]+)\s*\}\}');
    final names = <String>{};
    for (final s in steps) {
      for (final m in re.allMatches('${s.target} ${s.value}')) {
        final key = m.group(1);
        if (key != null && key.isNotEmpty) names.add(key);
      }
    }
    return names.toList(growable: false);
  }
}

/// Resultado de ejecución de un paso QA con tiempo real medido y evidencia opcional.
final class NanoQaStepResult {
  const NanoQaStepResult({
    required this.index,
    required this.step,
    required this.passed,
    required this.elapsedMs,
    this.detail = '',
    this.evidencePath,
  });

  final int index;
  final NanoQaStep step;
  final bool passed;
  final int elapsedMs;
  final String detail;
  final String? evidencePath;
}
