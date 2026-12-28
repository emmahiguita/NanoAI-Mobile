// nano_qa_relational_selector.dart — Motor de selectores relacionales tipo CSS y fixtures offline (estilo GKD).
//
// QUÉ HACE:
// Evalúa selectores expresivos sobre snapshots UI (`Map<String, dynamic>`) tanto en vivo como
// en fixtures JSON guardados offline, soportando relaciones padre-hijo (`>`), proximidad de
// hermano (`-`), atributos tipados (`id=`, `text=`, `desc=`, `matches=`) e índice (`#2`).
//
// CÓMO FUNCIONA:
// Parsea el selector en una cláusula de contexto opcional + cláusula objetivo, filtra los nodos
// del snapshot y valida contención geométrica/jerárquica (`>`) o misma banda horizontal/vertical (`-`).
//
// POR QUÉ EXISTE:
// Desambigua pantallas con botones repetidos ("Aceptar", "Agregar") o sin `resource-id` y permite
// depurar selectores sobre snapshots offline sin relanzar la app (< 200 líneas, SRP).
library;

import 'nano_qa_driver.dart';

/// Motor puro de selectores relacionales y depuración offline sobre snapshots UI.
abstract final class NanoQaRelationalSelector {
  /// Toca un nodo por selector relacional GKD (`>`, `-`, `id=`, `matches=`) o delega a `tapText`.
  static Future<(bool, String)> tapTarget(
    NanoQaDriver driver,
    NanoQaExtendedDriver? ext,
    String target,
  ) async {
    if (isRelational(target) && ext != null) {
      final matches = matchFixture(await driver.takeSnapshot(), target);
      if (matches.isNotEmpty) {
        final b = _boundsOf(matches.first);
        if (b != null) {
          final ok = await ext.tapAt((b.l + b.r) ~/ 2, (b.t + b.b) ~/ 2);
          return (ok, 'tapText($target [relacional])');
        }
      }
      return (false, 'tapText($target [relacional sin coincidencia])');
    }
    return (await driver.tapText(target), 'tapText($target)');
  }

  /// Evalúa visibilidad por texto plano o selector relacional (`>`, `-`, `id=`, `matches=`).
  static Future<(bool, String)> assertTarget(
    NanoQaDriver driver,
    String target, {
    required bool expectVisible,
  }) async {
    final visible = isRelational(target)
        ? matchFixture(await driver.takeSnapshot(), target).isNotEmpty
        : await driver.isTextVisible(target);
    final ok = expectVisible ? visible : !visible;
    final verb = expectVisible ? 'assertVisible' : 'assertNotVisible';
    return (ok, '$verb($target)');
  }

  /// Indica si [query] usa sintaxis relacional o predicados tipados de este motor.
  static bool isRelational(String query) {
    final q = query.trim();
    return q.contains(' > ') ||
        q.contains(' - ') ||
        q.startsWith('id=') ||
        q.startsWith('text=') ||
        q.startsWith('desc=') ||
        q.startsWith('matches=');
  }

  /// Evalúa [selector] sobre un [snapshot] (en vivo o cargado desde JSON offline) y retorna
  /// los nodos coincidentes ordenados por posición.
  static List<Map<String, dynamic>> matchFixture(
    Map<String, dynamic>? snapshot,
    String selector,
  ) {
    final raw = selector.trim();
    final rawNodes = snapshot?['nodes'];
    if (raw.isEmpty || rawNodes is! List) return const [];
    final nodes = rawNodes.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
    if (nodes.isEmpty) return const [];

    var targetIndex = 0;
    var expr = raw;
    final hashIdx = expr.lastIndexOf('#');
    if (hashIdx > 0 && hashIdx < expr.length - 1) {
      final parsed = int.tryParse(expr.substring(hashIdx + 1).trim());
      if (parsed != null && parsed >= 1) {
        targetIndex = parsed - 1;
        expr = expr.substring(0, hashIdx).trim();
      }
    }

    List<Map<String, dynamic>> matches;
    if (expr.contains(' > ')) {
      final parts = expr.split(' > ');
      final parentPred = parts.first.trim();
      final childPred = parts.last.trim();
      final anchors = nodes.where((n) => _matchesPredicate(n, parentPred)).toList();
      matches = nodes
          .where((n) => _matchesPredicate(n, childPred) && anchors.any((a) => _isAncestorOrContainer(a, n)))
          .toList();
    } else if (expr.contains(' - ')) {
      final parts = expr.split(' - ');
      final siblingPred = parts.first.trim();
      final targetPred = parts.last.trim();
      final anchors = nodes.where((n) => _matchesPredicate(n, siblingPred)).toList();
      matches = nodes
          .where((n) => _matchesPredicate(n, targetPred) && anchors.any((a) => _isNearbySibling(a, n)))
          .toList();
    } else {
      matches = nodes.where((n) => _matchesPredicate(n, expr)).toList();
    }

    if (targetIndex > 0) {
      return targetIndex < matches.length ? [matches[targetIndex]] : const [];
    }
    return matches;
  }

  static bool _matchesPredicate(Map<String, dynamic> node, String predicate) {
    final p = predicate.trim();
    if (p.isEmpty) return false;
    final id = (node['id'] ?? node['resourceId'] ?? '').toString().trim();
    final text = (node['text'] ?? '').toString().trim();
    final desc = (node['desc'] ?? node['description'] ?? '').toString().trim();
    final hint = (node['hint'] ?? '').toString().trim();

    if (p.startsWith('id=')) {
      final needle = p.substring(3).trim().toLowerCase();
      final lowId = id.toLowerCase();
      return needle.isNotEmpty && (lowId == needle || lowId.endsWith('/$needle') || lowId.endsWith(':$needle'));
    }
    if (p.startsWith('text=')) {
      final needle = p.substring(5).trim().toLowerCase();
      return needle.isNotEmpty && text.toLowerCase().contains(needle);
    }
    if (p.startsWith('desc=')) {
      final needle = p.substring(5).trim().toLowerCase();
      return needle.isNotEmpty && desc.toLowerCase().contains(needle);
    }
    if (p.startsWith('matches=')) {
      final pattern = p.substring(8).trim();
      if (pattern.isEmpty) return false;
      final re = RegExp(pattern, caseSensitive: false);
      return re.hasMatch(text) || re.hasMatch(desc) || re.hasMatch(id);
    }
    final low = p.toLowerCase();
    return text.toLowerCase().contains(low) ||
        desc.toLowerCase().contains(low) ||
        hint.toLowerCase().contains(low) ||
        id.toLowerCase().endsWith('/$low');
  }

  static bool _isAncestorOrContainer(Map<String, dynamic> anchor, Map<String, dynamic> child) {
    if (identical(anchor, child)) return false;
    final a = _boundsOf(anchor);
    final c = _boundsOf(child);
    if (a == null || c == null) return true;
    return c.l >= a.l - 12 && c.t >= a.t - 12 && c.r <= a.r + 12 && c.b <= a.b + 12;
  }

  static bool _isNearbySibling(Map<String, dynamic> anchor, Map<String, dynamic> target) {
    if (identical(anchor, target)) return false;
    final a = _boundsOf(anchor);
    final t = _boundsOf(target);
    if (a == null || t == null) return false;
    final aCy = (a.t + a.b) ~/ 2;
    final tCy = (t.t + t.b) ~/ 2;
    return (aCy - tCy).abs() <= 96;
  }

  static ({int l, int t, int r, int b})? _boundsOf(Map<String, dynamic> node) {
    final raw = node['bounds'];
    if (raw is List && raw.length >= 4) {
      final l = (raw[0] as num?)?.toInt();
      final t = (raw[1] as num?)?.toInt();
      final r = (raw[2] as num?)?.toInt();
      final b = (raw[3] as num?)?.toInt();
      if (l != null && t != null && r != null && b != null) return (l: l, t: t, r: r, b: b);
    }
    return null;
  }
}
