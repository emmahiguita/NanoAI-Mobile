// nano_agent_to_suite_compiler.dart — Compilador de trazas del agente IA a suites Zero-LLM.
//
// QUÉ HACE:
// Convierte una secuencia de acciones exitosas ejecutadas por el agente autónomo (o ARTEMIS)
// en una suite determinista `List<NanoQaStep>` ejecutable sin coste de tokens ni LLM.
//
// CÓMO FUNCIONA:
// Prioriza selectores semánticos (`tapText` / `tapById`) con fallback a coordenadas (`tapAt`),
// parametriza entradas de texto dinámicas (`{{input_N}}` o `{{clave_N}}` en secretos),
// e inserta esperas reactivas (`waitForVisible` / `waitForPackage`) entre transiciones.
//
// POR QUÉ EXISTE:
// Cierra el ciclo Exploración IA -> Macro determinista Zero-LLM (patrón Mobilerun/Poki)
// reutilizando el almacenamiento y ejecutor ya existentes en `Estudio QA` (< 145 líneas, SRP).
library;

import 'nano_qa_models.dart';

/// Evento normalizado proveniente de una ejecución exitosa del agente móvil.
final class NanoAgentTraceAction {
  const NanoAgentTraceAction({
    required this.type,
    this.packageName = '',
    this.text = '',
    this.resourceId = '',
    this.value = '',
    this.x = 0,
    this.y = 0,
    this.isSecret = false,
    this.waitTargetAfter = '',
  });

  /// Tipo de acción: `openApp`, `tap`, `longPress`, `type`, `swipe`, `back`, `openUrl`.
  final String type;
  final String packageName;
  final String text;
  final String resourceId;
  final String value;
  final int x;
  final int y;
  final bool isSecret;
  final String waitTargetAfter;
}

/// Compilador puro de trazas agénticas a scripts QA deterministas.
abstract final class NanoAgentToSuiteCompiler {
  static const _genericIds = <String>{
    'android:id/title',
    'android:id/text1',
    'android:id/text2',
    'android:id/summary',
  };

  /// Compila [trace] en una lista optimizada de [NanoQaStep] lista para [NanoQaStepRunner].
  static List<NanoQaStep> compile(
    List<NanoAgentTraceAction> trace, {
    String initialPackage = '',
    bool parameterizeInputs = true,
  }) {
    final steps = <NanoQaStep>[];
    var activePkg = initialPackage.trim();
    var inputIndex = 0;
    var secretIndex = 0;

    if (activePkg.isNotEmpty) {
      steps.add(NanoQaStep(action: NanoQaAction.openApp, target: activePkg, timeoutMs: 8000));
      steps.add(NanoQaStep(action: NanoQaAction.waitForPackage, target: activePkg, timeoutMs: 8000));
    }

    for (final ev in trace) {
      final pkg = ev.packageName.trim();
      if (pkg.isNotEmpty && pkg != activePkg && ev.type != 'openApp') {
        activePkg = pkg;
        steps.add(NanoQaStep(action: NanoQaAction.waitForPackage, target: pkg, timeoutMs: 6000));
      }

      switch (ev.type) {
        case 'openApp':
          final targetPkg = pkg.isNotEmpty ? pkg : ev.text.trim();
          if (targetPkg.isNotEmpty) {
            activePkg = targetPkg;
            steps.add(NanoQaStep(action: NanoQaAction.openApp, target: targetPkg, timeoutMs: 8000));
            steps.add(NanoQaStep(action: NanoQaAction.waitForPackage, target: targetPkg, timeoutMs: 8000));
          }
        case 'openUrl':
          if (ev.value.trim().isNotEmpty) {
            steps.add(NanoQaStep(action: NanoQaAction.openUrl, target: ev.value.trim()));
          }
        case 'tap':
          steps.add(_compileTap(ev));
        case 'longPress':
          if (ev.x > 0 && ev.y > 0) {
            steps.add(NanoQaStep(action: NanoQaAction.longPress, target: '${ev.x},${ev.y}'));
          }
        case 'type':
          if (ev.isSecret) {
            secretIndex++;
            steps.add(
              NanoQaStep(
                action: NanoQaAction.typeText,
                target: 'clave_$secretIndex',
                value: '{{clave_$secretIndex}}',
                description: 'Credencial parametrizada (no almacenada en claro)',
              ),
            );
          } else if (ev.value.isNotEmpty) {
            final typed = parameterizeInputs ? '{{input_${++inputIndex}}}' : ev.value;
            steps.add(NanoQaStep(action: NanoQaAction.typeText, value: typed));
          }
        case 'swipe':
          steps.add(NanoQaStep(action: NanoQaAction.swipe, value: ev.value.isEmpty ? 'up' : ev.value));
        case 'back':
          steps.add(const NanoQaStep(action: NanoQaAction.back));
      }

      final afterText = ev.waitTargetAfter.trim();
      if (afterText.isNotEmpty) {
        steps.add(NanoQaStep(action: NanoQaAction.waitForVisible, target: afterText, timeoutMs: 6000));
      }
    }

    if (steps.isNotEmpty && steps.last.action != NanoQaAction.snapshot) {
      steps.add(const NanoQaStep(action: NanoQaAction.snapshot));
    }
    return steps;
  }

  static NanoQaStep _compileTap(NanoAgentTraceAction ev) {
    final text = ev.text.trim();
    final id = ev.resourceId.trim();
    final idIsGeneric = id.isEmpty || _genericIds.contains(id) || id.endsWith(':id/label');

    if (text.isNotEmpty && idIsGeneric) {
      return NanoQaStep(action: NanoQaAction.tapText, target: text);
    }
    if (id.isNotEmpty && !idIsGeneric) {
      return NanoQaStep(action: NanoQaAction.tapById, target: id);
    }
    if (text.isNotEmpty) {
      return NanoQaStep(action: NanoQaAction.tapText, target: text);
    }
    return NanoQaStep(action: NanoQaAction.tapAt, target: '${ev.x},${ev.y}');
  }
}
