// nano_qa_script_generator.dart — Generador automático de scripts QA desde snapshot real.
//
// QUÉ HACE:
// Inspecciona los nodos visibles de `agentDumpSnapshot()` (`package`/`packageName`,
// `id`/`viewIdResourceName`, `text`, `desc`/`contentDescription`, `clickable`,
// `editable`/`supportsSetText`) y construye un script QA ejecutable (`nano.qa.script.v1`).
//
// CÓMO FUNCIONA:
// 1. Lee claves reales de `AccessibilityTreeDumper` (`package`, `id`, `desc`, `visible`,
//    `enabled`) con respaldo a claves heredadas de fixtures.
// 2. Agrega `openApp` si hay paquete y `waitForVisible` del primer texto visible.
// 3. Recorre nodos accionables únicos (editables -> `tap*` + `typeText` + `clearText`;
//    botones -> `tapById` o `tapText`) hasta 8 acciones y cierra con `snapshot`.
//
// POR QUÉ EXISTE:
// Evita escribir scripts `.json` a mano y corrige la pérdida de `package` e `id` (< 150 líneas).
library;

import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'nano_qa_step_runner.dart';

abstract final class NanoQaScriptGenerator {
  /// Genera una lista de [NanoQaStep] a partir de un snapshot de Accesibilidad.
  static List<NanoQaStep> fromSnapshot(Map<String, dynamic> snapshot) {
    final pkg = _firstNonEmpty(snapshot['package'], snapshot['packageName']);
    final rawNodes = snapshot['nodes'];
    final nodes = rawNodes is List
        ? rawNodes.whereType<Map>().toList(growable: false)
        : const <Map>[];

    final steps = <NanoQaStep>[
      if (pkg.isNotEmpty) NanoQaStep(action: NanoQaAction.openApp, target: pkg),
    ];

    final seenTargets = <String>{};
    var addedWait = false;

    for (final node in nodes) {
      if (node['visible'] == false || node['enabled'] == false) continue;
      if (node['windowType'] != null && node['windowType'] != 1) continue;
      final nodePkg = (node['package'] ?? '').toString().trim();
      if (pkg.isNotEmpty && nodePkg.isNotEmpty && nodePkg != pkg) continue;

      final text = (node['text'] ?? '').toString().trim();
      final desc = _firstNonEmpty(node['desc'], node['contentDescription']);
      final hint = (node['hint'] ?? '').toString().trim();
      final label = text.isNotEmpty
          ? text
          : (desc.isNotEmpty ? desc : hint);
      if (label == 'Dismiss' || label == 'Cerrar ventana') continue;
      final resId = _firstNonEmpty(node['id'], node['viewIdResourceName']);
      final clickable = node['clickable'] == true;
      final editable =
          node['supportsSetText'] == true || node['editable'] == true;

      if (!addedWait && label.isNotEmpty && label.length <= 48) {
        steps.add(NanoQaStep(action: NanoQaAction.waitForVisible, target: label));
        addedWait = true;
      }

      if (!clickable && !editable) continue;
      final key = resId.isNotEmpty ? resId : label;
      if (key.isEmpty || !seenTargets.add(key)) continue;

      final tapStep = resId.isNotEmpty
          ? NanoQaStep(action: NanoQaAction.tapById, target: resId)
          : NanoQaStep(action: NanoQaAction.tapText, target: label);

      steps.add(tapStep);
      if (editable) {
        steps.add(const NanoQaStep(action: NanoQaAction.typeText, value: 'prueba_qa'));
        steps.add(const NanoQaStep(action: NanoQaAction.clearText));
      }
      if (steps.length >= 10) break;
    }

    steps.add(const NanoQaStep(action: NanoQaAction.snapshot));
    return steps;
  }

  static String _firstNonEmpty(Object? primary, Object? fallback) {
    final first = (primary ?? '').toString().trim();
    if (first.isNotEmpty) return first;
    return (fallback ?? '').toString().trim();
  }

  /// Serializa [steps] a JSON estándar `nano.qa.script.v1`.
  static String toScriptJson({
    required String suiteName,
    required List<NanoQaStep> steps,
  }) {
    final payload = {
      'schema': 'nano.qa.script.v1',
      'suiteName': suiteName,
      'generatedAt': DateTime.now().toIso8601String(),
      'steps': [
        for (final s in steps)
          {
            'action': s.action.name,
            if (s.target.isNotEmpty) 'target': s.target,
            if (s.value.isNotEmpty) 'value': s.value,
            if (s.timeoutMs != 5000) 'timeoutMs': s.timeoutMs,
            if (s.retries > 0) 'retries': s.retries,
            if (s.description.isNotEmpty) 'description': s.description,
          },
      ],
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Guarda y comparte el script `.json` generado.
  static Future<void> exportScriptJson({
    required String suiteName,
    required List<NanoQaStep> steps,
  }) async {
    final dir = await getTemporaryDirectory();
    final name = 'script_qa_${DateTime.now().millisecondsSinceEpoch}.json';
    final file = File('${dir.path}/$name');
    await file.writeAsString(
      toScriptJson(suiteName: suiteName, steps: steps),
      flush: true,
    );
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json', name: name)],
        subject: 'Script QA · $suiteName',
      ),
    );
  }
}
