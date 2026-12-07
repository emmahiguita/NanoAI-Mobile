// nano_qa_advanced_actions.dart — Acciones profesionales QA (`extractText`, `assertEquals`, `callSuite`, `ifVisible`).
//
// QUÉ HACE:
// Implementa extracción de texto a variables (`{{clave}}`), aserción de igualdad exacta,
// sub-flujos reutilizables (`callSuite`) y ramificación condicional (`ifVisible` THEN/ELSE).
//
// CÓMO FUNCIONA:
// Opera sobre [NanoQaDriver]/[NanoQaExtendedDriver] y [NanoQaSuiteStore], mutando `runtimeVars`
// de la corrida activa y protegiendo la recursión con `maxCallDepth = 3`.
//
// POR QUÉ EXISTE:
// Eleva `Estudio QA` a nivel profesional (datos dinámicos + ramas condicionales) sin superar 199 líneas.
library;

import 'nano_qa_driver.dart';
import 'nano_qa_models.dart';
import 'nano_qa_suite_store.dart';

typedef NanoQaNestedRunner =
    Future<({bool allPassed, List<NanoQaStepResult> results})> Function(
      List<NanoQaStep> subSteps,
      int nextDepth,
    );

abstract final class NanoQaAdvancedActions {
  static const int maxCallDepth = 3;

  /// Extrae el texto visible del nodo con `resourceId == step.target` y lo guarda en `runtimeVars[step.value]`.
  static Future<(bool, String)> extractText(
    NanoQaStep step,
    NanoQaExtendedDriver? ext,
    Map<String, String> runtimeVars,
  ) async {
    final target = step.target.trim();
    final varName = step.value.trim();
    if (ext == null || target.isEmpty || varName.isEmpty) {
      return (false, 'extractText requiere objetivo (resourceId) y nombre de variable.');
    }
    final snap = await ext.takeSnapshot();
    final nodes = snap?['nodes'];
    if (nodes is! List) return (false, 'extractText($target): snapshot vacío.');
    String? extracted;
    for (final raw in nodes.whereType<Map>()) {
      final id = (raw['id'] ?? raw['resourceId'] ?? '').toString().trim();
      final text = (raw['text'] ?? '').toString().trim();
      final desc = (raw['desc'] ?? raw['description'] ?? '').toString().trim();
      final value = text.isNotEmpty ? text : desc;
      if ((id == target || (id.isNotEmpty && id.endsWith('/$target'))) && value.isNotEmpty) {
        extracted = value;
        break;
      }
    }
    if (extracted == null || extracted.isEmpty) {
      return (false, 'extractText($target): no se encontró texto visible.');
    }
    runtimeVars[varName] = extracted;
    return (true, 'extractText($target -> {{$varName}}="$extracted")');
  }

  /// Comprueba igualdad exacta entre `step.target` (resuelto) y `step.value`.
  static (bool, String) assertEquals(NanoQaStep step) {
    final actual = step.target.trim();
    final expected = step.value.trim();
    final ok = actual == expected;
    return (
      ok,
      ok
          ? 'assertEquals("$actual" == "$expected")'
          : 'assertEquals FAIL: observado "$actual", esperado "$expected"',
    );
  }

  /// Evalúa visibilidad de `step.target` y ejecuta la rama `suiteThen` o `suiteElse` (`then|else`).
  static Future<(bool, String)> ifVisible(
    NanoQaStep step, {
    required NanoQaDriver driver,
    required int depth,
    required NanoQaNestedRunner runNested,
  }) async {
    final needle = step.target.trim();
    if (needle.isEmpty) return (false, 'ifVisible requiere texto o resourceId objetivo.');
    final branches = step.value.split('|').map((s) => s.trim()).toList();
    final thenSuite = branches.isNotEmpty ? branches[0] : '';
    final elseSuite = branches.length > 1 ? branches[1] : '';

    final ext = driver is NanoQaExtendedDriver ? driver : null;
    final visible = needle.contains(':id/') && ext != null
        ? await ext.isIdVisible(needle)
        : await driver.isTextVisible(needle);
    final chosen = visible ? thenSuite : elseSuite;
    final branchLabel = visible ? 'THEN' : 'ELSE';
    if (chosen.isEmpty) {
      return (true, 'ifVisible($needle)=$visible -> rama $branchLabel sin sub-flujo (continúa).');
    }
    final (ok, detail) = await callSuite(
      NanoQaStep(action: NanoQaAction.callSuite, target: chosen),
      depth: depth,
      runNested: runNested,
    );
    return (ok, 'ifVisible($needle)=$visible [$branchLabel] -> $detail');
  }

  /// Ejecuta un sub-flujo guardado en [NanoQaSuiteStore] con guarda anti-ciclo.
  static Future<(bool, String)> callSuite(
    NanoQaStep step, {
    required int depth,
    required NanoQaNestedRunner runNested,
  }) async {
    final name = step.target.trim();
    if (name.isEmpty) return (false, 'callSuite requiere nombre de script guardado.');
    if (depth >= maxCallDepth) {
      return (false, 'callSuite($name) bloqueado: profundidad máxima ($maxCallDepth) alcanzada.');
    }
    final all = await NanoQaSuiteStore.listAll();
    final match = all.cast<NanoQaSavedSuite?>().firstWhere(
      (s) => s?.suiteName == name,
      orElse: () => null,
    );
    if (match == null || match.steps.isEmpty) {
      return (false, 'callSuite($name): script no encontrado en la biblioteca.');
    }
    final outcome = await runNested(match.steps, depth + 1);
    final passed = outcome.results.where((r) => r.passed).length;
    return (
      outcome.allPassed,
      'callSuite($name): $passed/${outcome.results.length} pasos ${outcome.allPassed ? "PASS" : "FAIL"}',
    );
  }

  /// Ejecuta una operación extendida si el driver implementa [NanoQaExtendedDriver].
  static Future<(bool, String)> runExt(
    NanoQaExtendedDriver? ext,
    String label,
    Future<bool> Function(NanoQaExtendedDriver e) call,
  ) async =>
      ext == null ? (false, '$label no soportado') : (await call(ext), label);

  /// Parsea coordenadas `x,y` y ejecuta un gesto puntual sobre [NanoQaExtendedDriver].
  static Future<(bool, String)> runPoint(
    NanoQaExtendedDriver? ext,
    String label,
    String coords,
    Future<bool> Function(NanoQaExtendedDriver e, int x, int y) call,
  ) async {
    final parts = coords.split(',');
    final x = parts.length >= 2 ? int.tryParse(parts[0].trim()) : null;
    final y = parts.length >= 2 ? int.tryParse(parts[1].trim()) : null;
    if (ext == null || x == null || y == null) return (false, '$label inválido');
    return (await call(ext, x, y), label);
  }

  /// Captura snapshot UI y evidencia PNG (si está disponible) para auditoría visual.
  static Future<(bool, String, String?)> runSnapshot(
    NanoQaDriver driver,
    NanoQaExtendedDriver? ext,
  ) async {
    if (ext != null) {
      final ev = await ext.captureEvidenceSnapshot(prefix: 'snapshot');
      if (ev.snapshot != null) {
        final count = (ev.snapshot!['nodes'] as List?)?.length ?? 0;
        final err = (ev.snapshot!['screenshotErrorCode'] as num?)?.toInt() ?? 0;
        final suffix = ev.evidencePath != null
            ? ' · captura PNG'
            : (err != 0 ? ' · sin PNG (FLAG_SECURE/err=$err)' : '');
        return (true, 'snapshot($count nodos$suffix)', ev.evidencePath);
      }
    }
    final snap = await driver.takeSnapshot();
    final count = (snap?['nodes'] as List?)?.length ?? 0;
    return (snap != null, 'snapshot($count nodos)', null);
  }
}
