/// Resuelve un campo editable por la identidad pronunciada por el usuario.
library;

import 'semantic/nano_ui_object.dart';
import 'semantic/screen_graph.dart';
import 'surface_resolver_types.dart';

/// Devuelve todos los destinos editables grounded para que el caller exija unicidad.
///
/// Si el campo carece de `resourceId` o `description` estable, solo admite `editable=true`
/// cuando es el único editable visible; así sobrevive al reemplazo del placeholder.
class EntityInputSurfaceResolver {
  const EntityInputSurfaceResolver();

  /// Busca campos editables en [graph] que coincidan con [entity] (y opcionalmente [packageName]).
  List<ResolvedSurface> resolve(
    ScreenGraph graph,
    String entity, {
    String packageName = '',
  }) {
    final key = normalizeSurfaceText(entity);
    if (key.isEmpty || key.contains(';')) return const [];
    final editables = _editables(graph, packageName);
    if (editables.isEmpty) return const [];

    var candidates = editables
        .where((object) => _identities(object).any((value) => value == key))
        .toList(growable: false);
    var exact = true;
    if (candidates.isEmpty) {
      exact = false;
      candidates = editables
          .where(
            (object) => _identities(object).any((value) => value.contains(key)),
          )
          .toList(growable: false);
    }

    final resolved = <ResolvedSurface>[];
    for (final object in candidates) {
      final selector = _stableSelector(
        object,
        onlyEditable: editables.length == 1,
      );
      if (selector == null) continue;
      resolved.add(
        ResolvedSurface(
          object,
          selector,
          exact ? 'exact named input' : 'partial named input',
        ),
      );
    }
    return List.unmodifiable(resolved);
  }

  /// Fallback permitido solo tras una transición explícita: exige exactamente un editable visible.
  List<ResolvedSurface> resolveSoleEditable(
    ScreenGraph graph, {
    String packageName = '',
  }) {
    final editables = _editables(graph, packageName);
    if (editables.length != 1) return const [];
    final object = editables.single;
    final selector = _stableSelector(object, onlyEditable: true);
    if (selector == null) return const [];
    return [
      ResolvedSurface(object, selector, 'sole editable after transition'),
    ];
  }

  List<NanoUiObject> _editables(ScreenGraph graph, String packageName) {
    final expectedPackage = packageName.trim().toLowerCase();
    return graph.objects
        .where(
          (object) =>
              object.visible &&
              object.enabled &&
              object.editable &&
              (expectedPackage.isEmpty ||
                  object.packageName.trim().toLowerCase() == expectedPackage),
        )
        .toList(growable: false);
  }

  Iterable<String> _identities(NanoUiObject object) sync* {
    for (final value in [
      object.text,
      object.description,
      object.label,
      object.resourceId.replaceAll(RegExp(r'[_./:-]+'), ' '),
    ]) {
      final normalized = normalizeSurfaceText(value);
      if (normalized.isNotEmpty) yield normalized;
    }
  }

  String? _stableSelector(NanoUiObject object, {required bool onlyEditable}) {
    final parts = <String>[
      if (object.packageName.isNotEmpty) 'pkg=${object.packageName}',
    ];
    if (object.resourceId.isNotEmpty && !object.resourceId.contains(';')) {
      parts.add('id=${object.resourceId}');
    } else if (onlyEditable) {
      // `editable=true` sigue apuntando al único campo tras ACTION_SET_TEXT.
    } else if (object.description.isNotEmpty &&
        !object.description.contains(';')) {
      parts.add('desc=${object.description}');
    } else {
      return null;
    }
    parts.add('editable=true');
    return parts.join(';');
  }
}
