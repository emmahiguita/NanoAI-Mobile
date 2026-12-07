// nano_qa_snapshot_matcher.dart — Utilidades de búsqueda grounded sobre [NanoSnapshot].
//
// QUÉ HACE:
// Localiza nodos visibles por `id` (`viewIdResourceName`), texto/descripción/hint o
// capacidad de edición enfocada dentro de un [NanoSnapshot] real.
//
// CÓMO FUNCIONA:
// Opera de forma pura sobre `snap.visibleNodes` y `snap.visibleEditables()` usando
// coincidencia exacta o por sufijo (`:id` / `/id`) para IDs de recursos Android.
//
// POR QUÉ EXISTE:
// Separa la inspección semántica de nodos del adaptador de canal en
// [NanoAccessibilityQaDriver] para respetar SRP y el límite `< 200` líneas.
library;

import '../../../../core/services/nano_runtime_api.dart';
import '../perception/nano_snapshot.dart';

abstract final class NanoQaSnapshotMatcher {
  /// Busca un nodo visible y habilitado por [resourceId] completo o corto.
  static NanoNode? findById(NanoSnapshot snap, String resourceId) {
    final needle = resourceId.trim().toLowerCase();
    if (needle.isEmpty) return null;
    for (final node in snap.visibleNodes) {
      final id = node.id.toLowerCase();
      if (id == needle || id.endsWith(':$needle') || id.endsWith('/$needle')) {
        return node;
      }
    }
    return null;
  }

  /// Devuelve `true` si [text] aparece en `text`, `description` o `hint` visibles.
  static bool containsVisibleText(NanoSnapshot snap, String text) {
    final needle = text.trim().toLowerCase();
    if (needle.isEmpty) return false;
    for (final node in snap.visibleNodes) {
      if (node.text.toLowerCase().contains(needle) ||
          node.description.toLowerCase().contains(needle) ||
          node.hint.toLowerCase().contains(needle)) {
        return true;
      }
    }
    return false;
  }

  /// Prioriza el editor enfocado actual; si ninguno tiene foco, usa el primer visible.
  static NanoNode? resolveEditableNode(NanoSnapshot snap) {
    final editables = snap.visibleEditables();
    for (final n in editables) {
      if (n.focused) return n;
    }
    return editables.isNotEmpty ? editables.first : null;
  }

  /// Genera una firma determinista ligera del estado visible para verificar transiciones post-acción.
  static String snapshotSignature(NanoSnapshot snap) {
    final buf = StringBuffer(snap.package)..write('|')..write(snap.visibleNodes.length);
    var taken = 0;
    for (final n in snap.visibleNodes) {
      final label = n.text.trim().isNotEmpty ? n.text.trim() : n.description.trim();
      if (label.isEmpty) continue;
      buf..write('|')..write(label.length > 24 ? label.substring(0, 24) : label);
      if (++taken >= 12) break;
    }
    return buf.toString();
  }

  /// Devuelve hasta [limit] nodos ordenados por relevancia, viewport seguro y separación espacial.
  /// Soporta desambiguación por índice (`"COP#2"`) y selector relacional (`"padre > hijo"` estilo GKD).
  static List<NanoNode> findRankedTextNodes(NanoSnapshot snap, String text, {int limit = 4}) {
    final raw = text.trim();
    if (raw.isEmpty) return const [];
    var targetIndex = 0;
    var query = raw;
    String? parentFilter;
    if (query.contains(' > ')) {
      final parts = query.split(' > ');
      parentFilter = parts.first.trim().toLowerCase();
      query = parts.last.trim();
    }
    final hashIdx = query.lastIndexOf('#');
    if (hashIdx > 0 && hashIdx < query.length - 1) {
      final parsed = int.tryParse(query.substring(hashIdx + 1));
      if (parsed != null && parsed >= 1) {
        targetIndex = parsed - 1;
        query = query.substring(0, hashIdx).trim();
      }
    }
    final needle = query.toLowerCase();
    final scored = <({NanoNode node, int score})>[];
    for (final node in snap.visibleNodes) {
      final b = node.bounds;
      if (b.width < 12 || b.height < 12) continue;
      if (parentFilter != null && !_hasMatchingAncestor(snap, node, parentFilter)) continue;
      final t = node.text.trim().toLowerCase();
      final d = node.description.trim().toLowerCase();
      var score = 0;
      if (t == needle) {
        score = 400;
      } else if (d == needle) {
        score = 300;
      } else if (t.contains(needle)) {
        score = 200;
      } else if (d.contains(needle)) {
        score = 100;
      } else {
        continue;
      }
      if (b.top >= 450 && b.bottom <= 2200) score += 50;
      if (node.clickable || snap.tapTargetFor(node).clickable) score += 25;
      scored.add((node: node, score: score));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    if (targetIndex > 0) {
      return targetIndex < scored.length ? [scored[targetIndex].node] : const [];
    }
    final picked = <NanoNode>[];
    for (final entry in scored) {
      final eb = entry.node.bounds;
      final duplicateSpot = picked.any(
        (p) => (p.bounds.left - eb.left).abs() < 40 && (p.bounds.top - eb.top).abs() < 40,
      );
      if (!duplicateSpot) picked.add(entry.node);
      if (picked.length >= limit) break;
    }
    return picked;
  }

  /// Resuelve el mejor nodo visible por texto/descripción priorizando nodos no cortados y clickables.
  static NanoNode? findBestTextNode(NanoSnapshot snap, String text) {
    final ranked = findRankedTextNodes(snap, text, limit: 1);
    return ranked.isEmpty ? null : ranked.first;
  }

  /// Localiza los bounds reales de [node] y ejecuta gesto táctil real (`agentTapAt`) en el centro
  /// exacto de [node] (evita que `tapTargetFor` escale a un `RecyclerView` de 2 columnas y toque el
  /// divisor vacío central), con fallback a `agentClickTarget` sobre `tapTargetFor(node)`.
  static Future<bool> clickNode(
    NanoRuntimeApi runtime,
    NanoSnapshot snap,
    NanoNode node,
  ) async {
    final nb = node.bounds;
    final target = snap.tapTargetFor(node);
    final touchBounds = (nb.width > 0 && nb.height > 0) ? nb : target.bounds;
    if (touchBounds.width <= 0 || touchBounds.height <= 0) return false;
    final cx = (touchBounds.left + touchBounds.right) ~/ 2;
    final cy = (touchBounds.top + touchBounds.bottom) ~/ 2;
    if (cx > 0 && cy > 0 && await runtime.agentTapAt(cx, cy)) return true;
    final res = await runtime.agentClickTarget(
      packageName: target.packageName.isNotEmpty ? target.packageName : snap.package,
      resourceId: target.id,
      className: target.type,
      text: target.text,
      description: target.description,
      bounds: [target.bounds.left, target.bounds.top, target.bounds.right, target.bounds.bottom],
    );
    return res?['ok'] == true;
  }

  static bool _hasMatchingAncestor(NanoSnapshot snap, NanoNode node, String ancestorNeedle) {
    var parent = node.parentIndex;
    while (parent != null && parent >= 0 && parent < snap.nodes.length) {
      final p = snap.nodes[parent];
      if (p.text.toLowerCase().contains(ancestorNeedle) ||
          p.description.toLowerCase().contains(ancestorNeedle) ||
          p.id.toLowerCase().contains(ancestorNeedle)) {
        return true;
      }
      parent = p.parentIndex;
    }
    return false;
  }
}
