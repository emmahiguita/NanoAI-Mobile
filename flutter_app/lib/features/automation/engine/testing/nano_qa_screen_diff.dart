// nano_qa_screen_diff.dart — Detección ligera de cambios de pantalla y matching espacial.
//
// QUÉ HACE:
// Compara dos snapshots UI (`before` y `after`) para determinar si una acción provocó
// un cambio real en pantalla (`screenChanged`), calcula elementos añadidos/movidos y
// ofrece matching por proximidad espacial (`40pt`) como respaldo determinista.
//
// CÓMO FUNCIONA:
// Opera sobre los mapas serializados de [NanoQaDriver.takeSnapshot()] (compatibles con
// Android Accessibility y iOS WDA XML) ignorando nodos volátiles como relojes de barra.
//
// POR QUÉ EXISTE:
// Reduce reintentos ciegos y llamadas VLM innecesarias tanto en Android como en iOS
// manteniendo lógica pura sin dependencias de plataforma (< 150 líneas, SRP).
library;

import 'dart:math' as math;

/// Resumen compacto de diferencias entre dos snapshots consecutivos.
final class NanoScreenDiffResult {
  const NanoScreenDiffResult({
    required this.screenChanged,
    required this.packageChanged,
    required this.addedLabels,
    required this.movedCount,
  });

  final bool screenChanged;
  final bool packageChanged;
  final List<String> addedLabels;
  final int movedCount;
}

/// Utilidades puras de diff de pantalla y búsqueda espacial para Android e iOS.
abstract final class NanoQaScreenDiff {
  static final RegExp _clockRe = RegExp(r'^\d{1,2}:\d{2}(\s?[ap]\.?m\.?)?$', caseSensitive: false);

  /// Compara [before] y [after] e indica si hubo cambio real de estado visible.
  static NanoScreenDiffResult compare(
    Map<String, dynamic>? before,
    Map<String, dynamic>? after,
  ) {
    if (before == null || after == null) {
      return const NanoScreenDiffResult(
        screenChanged: true,
        packageChanged: false,
        addedLabels: [],
        movedCount: 0,
      );
    }
    final pkgBefore = _str(before['package']);
    final pkgAfter = _str(after['package']);
    final packageChanged = pkgBefore.isNotEmpty && pkgAfter.isNotEmpty && pkgBefore != pkgAfter;

    final mapBefore = _indexNodes(before);
    final mapAfter = _indexNodes(after);

    final added = <String>[];
    var moved = 0;

    for (final entry in mapAfter.entries) {
      final prev = mapBefore[entry.key];
      if (prev == null) {
        added.add(entry.key);
      } else if (_distance(prev, entry.value) > 12.0) {
        moved++;
      }
    }

    final removedCount = mapBefore.keys.where((k) => !mapAfter.containsKey(k)).length;
    final changed = packageChanged || added.isNotEmpty || removedCount > 0 || moved > 0;

    return NanoScreenDiffResult(
      screenChanged: changed,
      packageChanged: packageChanged,
      addedLabels: added.take(15).toList(growable: false),
      movedCount: moved,
    );
  }

  /// Encuentra el nodo más cercano a ([targetX], [targetY]) dentro de [maxDistance] px/pt.
  /// Útil para replay resiliente cuando cambia ligeramente el texto o estructura del árbol.
  static Map<String, dynamic>? findNearestNode(
    Map<String, dynamic>? snapshot, {
    required int targetX,
    required int targetY,
    double maxDistance = 40.0,
    String expectedRole = '',
  }) {
    if (snapshot == null) return null;
    final nodes = snapshot['nodes'];
    if (nodes is! List) return null;

    final roleNeedle = expectedRole.trim().toLowerCase();
    Map<String, dynamic>? best;
    var bestDist = maxDistance;

    for (final raw in nodes.whereType<Map>()) {
      final map = Map<String, dynamic>.from(raw);
      if (roleNeedle.isNotEmpty) {
        final type = _str(map['type']).toLowerCase();
        if (!type.contains(roleNeedle)) continue;
      }
      final center = _centerOf(map);
      if (center == null) continue;
      final dist = _distance(center, (targetX.toDouble(), targetY.toDouble()));
      if (dist <= bestDist) {
        bestDist = dist;
        best = map;
      }
    }
    return best;
  }

  static Map<String, (double, double)> _indexNodes(Map<String, dynamic> snap) {
    final out = <String, (double, double)>{};
    final nodes = snap['nodes'];
    if (nodes is! List) return out;
    for (final raw in nodes.whereType<Map>()) {
      final text = _str(raw['text']);
      final desc = _str(raw['description']);
      final id = _str(raw['id']);
      final key = text.isNotEmpty ? text : (desc.isNotEmpty ? desc : id);
      if (key.isEmpty || _clockRe.hasMatch(key)) continue;
      final center = _centerOf(raw);
      if (center == null) continue;
      out[key] = center;
    }
    return out;
  }

  static (double, double)? _centerOf(Map raw) {
    final b = raw['bounds'];
    if (b is List && b.length >= 4) {
      final l = (b[0] as num?)?.toDouble() ?? 0;
      final t = (b[1] as num?)?.toDouble() ?? 0;
      final r = (b[2] as num?)?.toDouble() ?? 0;
      final bm = (b[3] as num?)?.toDouble() ?? 0;
      if (r <= l || bm <= t) return null;
      return ((l + r) / 2.0, (t + bm) / 2.0);
    }
    return null;
  }

  static double _distance((double, double) a, (double, double) b) {
    final dx = a.$1 - b.$1;
    final dy = a.$2 - b.$2;
    return math.sqrt(dx * dx + dy * dy);
  }

  static String _str(Object? v) => (v ?? '').toString().trim();
}
