// nano_qa_suite_store.dart — Biblioteca persistente de suites QA con escritura atómica.
//
// QUÉ HACE:
// Persiste la última suite activa (`nano_qa_last_suite.json`) y la biblioteca multi-script
// (`nano_qa_library.json`, hasta 30 scripts) para listar, editar y re-ejecutar suites QA.
//
// CÓMO FUNCIONA:
// Serializa escrituras mediante una cola encadenada (`_writeQueue`) y usa archivos temporales
// `.tmp` seguidos de `rename` atómico para evitar corrupción si el proceso muere durante I/O.
//
// POR QUÉ EXISTE:
// Garantiza integridad de datos y elimina condiciones de carrera al guardar o borrar (< 180 líneas).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:path_provider/path_provider.dart';

import 'nano_qa_builtin_suites.dart';
import 'nano_qa_script_generator.dart';
import 'nano_qa_script_parser.dart';
import 'nano_qa_step_runner.dart';

/// Entrada guardada dentro de la biblioteca de scripts QA.
final class NanoQaSavedSuite {
  const NanoQaSavedSuite({
    required this.suiteName,
    required this.steps,
    required this.updatedAtIso,
  });

  final String suiteName;
  final List<NanoQaStep> steps;
  final String updatedAtIso;
}

final class NanoQaSuiteStore {
  NanoQaSuiteStore._();

  static const _maxSuites = 30;
  static ({String suiteName, List<NanoQaStep> steps})? _cachedLast;
  static List<NanoQaSavedSuite>? _cachedLibrary;
  static Future<void> _writeQueue = Future<void>.value();

  /// Encola una operación de escritura para evitar corrupción por accesos concurrentes.
  static Future<void> _serializedWrite(Future<void> Function() task) {
    final next = _writeQueue.then((_) => task());
    _writeQueue = next.catchError((Object e) {
      debugPrint('[NanoQaSuiteStore] Error de escritura: $e');
    });
    return next;
  }

  /// Guarda la suite activa y la inserta/actualiza al inicio de la biblioteca.
  static Future<void> save({
    required String suiteName,
    required List<NanoQaStep> steps,
  }) => _serializedWrite(() async {
    if (steps.isEmpty) return;
    final cleanSteps = List<NanoQaStep>.unmodifiable(steps);
    _cachedLast = (suiteName: suiteName, steps: cleanSteps);

    final lib = List<NanoQaSavedSuite>.from(await listAll())
      ..removeWhere((s) => s.suiteName == suiteName)
      ..insert(
        0,
        NanoQaSavedSuite(
          suiteName: suiteName,
          steps: cleanSteps,
          updatedAtIso: DateTime.now().toIso8601String(),
        ),
      );
    if (lib.length > _maxSuites) lib.removeRange(_maxSuites, lib.length);
    _cachedLibrary = List<NanoQaSavedSuite>.unmodifiable(lib);

    await _writeAtomic(
      'nano_qa_last_suite.json',
      NanoQaScriptGenerator.toScriptJson(suiteName: suiteName, steps: cleanSteps),
    );
    await _persistLibrary(lib);
  });

  /// Carga la última suite guardada o devuelve `null` si aún no existe ninguna.
  static Future<({String suiteName, List<NanoQaStep> steps})?> loadLast() async {
    if (_cachedLast != null) return _cachedLast;
    try {
      final file = await _resolveFile('nano_qa_last_suite.json');
      if (!await file.exists()) return null;
      final parsed = NanoQaScriptParser.parse(await file.readAsString());
      _cachedLast = parsed;
      return parsed;
    } catch (e) {
      debugPrint('[NanoQaSuiteStore] No se pudo cargar última suite: $e');
      return null;
    }
  }

  /// Devuelve todos los scripts guardados más las pruebas integradas de Nano.
  static Future<List<NanoQaSavedSuite>> listAll() async {
    if (_cachedLibrary != null) return _cachedLibrary!;
    try {
      final file = await _resolveFile('nano_qa_library.json');
      if (!await file.exists()) {
        final last = await loadLast();
        final seed = last == null
            ? const <NanoQaSavedSuite>[]
            : [
                NanoQaSavedSuite(
                  suiteName: last.suiteName,
                  steps: last.steps,
                  updatedAtIso: DateTime.now().toIso8601String(),
                ),
              ];
        return _cachedLibrary = NanoQaBuiltinSuites.mergeWithSaved(seed);
      }
      final raw = jsonDecode(await file.readAsString());
      if (raw is! List) return _cachedLibrary = NanoQaBuiltinSuites.all;
      final out = <NanoQaSavedSuite>[];
      for (final item in raw.whereType<Map>()) {
        try {
          final parsed = NanoQaScriptParser.parse(jsonEncode(item));
          out.add(
            NanoQaSavedSuite(
              suiteName: parsed.suiteName,
              steps: parsed.steps,
              updatedAtIso: (item['updatedAtIso'] ?? '').toString(),
            ),
          );
        } catch (e) {
          debugPrint('[NanoQaSuiteStore] Entrada omitida por formato inválido: $e');
        }
      }
      return _cachedLibrary = NanoQaBuiltinSuites.mergeWithSaved(out);
    } catch (e) {
      debugPrint('[NanoQaSuiteStore] Error leyendo biblioteca: $e');
      return NanoQaBuiltinSuites.all;
    }
  }

  /// Elimina un script por nombre y limpia `last_suite` si correspondía al eliminado.
  static Future<void> deleteByName(String suiteName) => _serializedWrite(() async {
    final lib = List<NanoQaSavedSuite>.from(await listAll())
      ..removeWhere((s) => s.suiteName == suiteName && !NanoQaBuiltinSuites.isBuiltin(suiteName));
    _cachedLibrary = NanoQaBuiltinSuites.mergeWithSaved(lib);
    await _persistLibrary(lib);
    if (_cachedLast?.suiteName == suiteName) {
      _cachedLast = null;
      final lastFile = await _resolveFile('nano_qa_last_suite.json');
      if (await lastFile.exists()) await lastFile.delete();
    }
  });

  static Future<void> _persistLibrary(List<NanoQaSavedSuite> lib) {
    final encoded = [
      for (final s in lib)
        {
          'suiteName': s.suiteName,
          'updatedAtIso': s.updatedAtIso,
          'steps': [
            for (final st in s.steps)
              {
                'action': st.action.name,
                if (st.target.isNotEmpty) 'target': st.target,
                if (st.value.isNotEmpty) 'value': st.value,
                'timeoutMs': st.timeoutMs,
                if (st.retries > 0) 'retries': st.retries,
                if (st.description.isNotEmpty) 'description': st.description,
              },
          ],
        },
    ];
    return _writeAtomic('nano_qa_library.json', jsonEncode(encoded));
  }

  static Future<void> _writeAtomic(String name, String content) async {
    final target = await _resolveFile(name);
    final tmp = File('${target.path}.tmp');
    await tmp.writeAsString(content, flush: true);
    await tmp.rename(target.path);
  }

  static Future<File> _resolveFile(String name) async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/$name');
  }
}
