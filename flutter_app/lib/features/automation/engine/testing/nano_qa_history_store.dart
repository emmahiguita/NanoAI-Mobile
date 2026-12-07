// nano_qa_history_store.dart — Historial persistente de ejecuciones QA con escritura atómica.
//
// QUÉ HACE:
// Guarda y recupera el historial de corridas QA (`APROBADO` / `CON FALLOS`, suite, pasos
// aprobados/totales, latencia total en ms y marca temporal) para la pestaña "Historial".
//
// CÓMO FUNCIONA:
// Almacena hasta 40 registros en `nano_qa_run_history.json` usando cola serializada y
// escritura atómica `.tmp` → `rename`, evitando truncamiento ante cierres abruptos.
//
// POR QUÉ EXISTE:
// Da trazabilidad segura y determinista a cada corrida QA sin fugas ni corrupción (< 140 líneas).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:path_provider/path_provider.dart';

/// Registro compacto de una ejecución QA completada.
final class NanoQaRunRecord {
  const NanoQaRunRecord({
    required this.suiteName,
    required this.allPassed,
    required this.passedCount,
    required this.totalCount,
    required this.totalMs,
    required this.executedAtIso,
  });

  final String suiteName;
  final bool allPassed;
  final int passedCount;
  final int totalCount;
  final int totalMs;
  final String executedAtIso;

  Map<String, dynamic> toJson() => {
    'suiteName': suiteName,
    'allPassed': allPassed,
    'passedCount': passedCount,
    'totalCount': totalCount,
    'totalMs': totalMs,
    'executedAtIso': executedAtIso,
  };

  factory NanoQaRunRecord.fromJson(Map<dynamic, dynamic> j) => NanoQaRunRecord(
    suiteName: (j['suiteName'] ?? 'Suite QA').toString(),
    allPassed: j['allPassed'] == true,
    passedCount: (j['passedCount'] as num?)?.toInt() ?? 0,
    totalCount: (j['totalCount'] as num?)?.toInt() ?? 0,
    totalMs: (j['totalMs'] as num?)?.toInt() ?? 0,
    executedAtIso: (j['executedAtIso'] ?? '').toString(),
  );
}

final class NanoQaHistoryStore {
  NanoQaHistoryStore._();

  static const _maxEntries = 40;
  static List<NanoQaRunRecord>? _cached;
  static Future<void> _writeQueue = Future<void>.value();

  static Future<void> _serialized(Future<void> Function() task) {
    final next = _writeQueue.then((_) => task());
    _writeQueue = next.catchError((Object e) {
      debugPrint('[NanoQaHistoryStore] Error de escritura: $e');
    });
    return next;
  }

  /// Registra una nueva ejecución al inicio del historial y persiste de forma atómica.
  static Future<void> record({
    required String suiteName,
    required bool allPassed,
    required int passedCount,
    required int totalCount,
    required int totalMs,
  }) => _serialized(() async {
    final list = List<NanoQaRunRecord>.from(await listAll());
    list.insert(
      0,
      NanoQaRunRecord(
        suiteName: suiteName,
        allPassed: allPassed,
        passedCount: passedCount,
        totalCount: totalCount,
        totalMs: totalMs,
        executedAtIso: DateTime.now().toIso8601String(),
      ),
    );
    if (list.length > _maxEntries) list.removeRange(_maxEntries, list.length);
    _cached = List<NanoQaRunRecord>.unmodifiable(list);
    await _persistAtomic(list);
  });

  /// Devuelve el historial ordenado del más reciente al más antiguo.
  static Future<List<NanoQaRunRecord>> listAll() async {
    if (_cached != null) return _cached!;
    try {
      final file = await _resolveFile();
      if (!await file.exists()) return _cached = const [];
      final raw = jsonDecode(await file.readAsString());
      if (raw is! List) return _cached = const [];
      _cached = List<NanoQaRunRecord>.unmodifiable(
        raw.whereType<Map>().map(NanoQaRunRecord.fromJson),
      );
      return _cached!;
    } catch (e) {
      debugPrint('[NanoQaHistoryStore] Error leyendo historial: $e');
      return const [];
    }
  }

  /// Limpia el historial de ejecuciones guardado.
  static Future<void> clear() => _serialized(() async {
    _cached = const [];
    await _persistAtomic(const []);
  });

  static Future<void> _persistAtomic(List<NanoQaRunRecord> list) async {
    final file = await _resolveFile();
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode([for (final r in list) r.toJson()]), flush: true);
    await tmp.rename(file.path);
  }

  static Future<File> _resolveFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/nano_qa_run_history.json');
  }
}
