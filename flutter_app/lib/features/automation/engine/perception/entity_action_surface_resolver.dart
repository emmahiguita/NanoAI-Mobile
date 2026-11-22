/// Resuelve una entidad nombrada por el usuario a una acción UI clicable única.
library;

import 'semantic/nano_ui_object.dart';
import 'semantic/screen_graph.dart';
import 'surface_resolver_types.dart';

/// Resuelve una entidad nombrada a una acción UI observada y única.
///
/// Prioriza igualdad semántica exacta; solo usa coincidencia parcial cuando
/// produce un único destino clicable. Nunca usa coordenadas ni elige `first`.
class EntityActionSurfaceResolver {
  const EntityActionSurfaceResolver();

  /// Busca destinos clicables en [graph] que coincidan con [entity].
  List<ResolvedSurface> resolve(ScreenGraph graph, String entity) {
    final key = normalizeSurfaceText(entity);
    if (key.isEmpty || key.contains(';')) return const [];

    final eligible = graph.objects
        .where(
          (object) =>
              object.visible &&
              object.enabled &&
              !object.editable &&
              !object.isEditableRole,
        )
        .toList(growable: false);

    var anchors = eligible
        .where((object) => _labels(object).any((value) => value == key))
        .toList(growable: false);
    var exact = true;
    if (anchors.isEmpty) {
      exact = false;
      anchors = eligible
          .where((object) => _labels(object).any((value) => value.contains(key)))
          .toList(growable: false);
    }

    final byTapTarget = <String, ResolvedSurface>{};
    for (final anchor in anchors) {
      final tapTarget = _findClickableAncestor(graph, anchor);
      if (tapTarget == null) continue;
      final selector = _semanticSelector(anchor, key);
      if (selector == null) continue;
      byTapTarget.putIfAbsent(
        tapTarget.id,
        () => ResolvedSurface(
          anchor,
          selector,
          exact ? 'exact visible action' : 'unique partial visible action',
        ),
      );
    }
    return List.unmodifiable(byTapTarget.values);
  }

  NanoUiObject? _findClickableAncestor(ScreenGraph graph, NanoUiObject anchor) {
    var tapTarget = anchor;
    for (var depth = 0; depth < 4; depth++) {
      if (tapTarget.visible && tapTarget.enabled && tapTarget.clickable) {
        return tapTarget;
      }
      final parent = graph.parentOf(tapTarget.id);
      if (parent == null) return null;
      tapTarget = parent;
    }
    return tapTarget.visible && tapTarget.enabled && tapTarget.clickable
        ? tapTarget
        : null;
  }

  Iterable<String> _labels(NanoUiObject object) sync* {
    for (final value in [object.text, object.description, object.label]) {
      final normalized = normalizeSurfaceText(value);
      if (normalized.isNotEmpty) yield normalized;
    }
  }

  String? _semanticSelector(NanoUiObject object, String entityKey) {
    final identities = <(String, String)>[
      ('text', object.text),
      ('desc', object.description),
      ('text', object.label),
    ];
    for (final identity in identities) {
      final value = identity.$2.trim();
      if (value.isEmpty || value.contains(';')) continue;
      final normalized = normalizeSurfaceText(value);
      if (normalized != entityKey && !normalized.contains(entityKey)) continue;
      return <String>[
        if (object.packageName.isNotEmpty) 'pkg=${object.packageName}',
        if (object.resourceId.isNotEmpty) 'id=${object.resourceId}',
        '${identity.$1}=$value',
        'editable=false',
      ].join(';');
    }
    return null;
  }
}
