/// Consultas estructurales puras sobre [ScreenGraph] y [NanoUiObject].
///
/// Separa el recorrido de árbol (ancestros, hijos, bounds, selección) de la
/// toma de decisiones de navegación en `GoalDirectedNavigator`.
library;

import '../perception/current_situation.dart' show navigationEntityKey;
import '../perception/nano_snapshot.dart' show NanoBounds;
import '../perception/semantic/nano_ui_object.dart';
import '../perception/semantic/screen_graph.dart';
import '../perception/semantic/semantic_role.dart';

/// Compara dos textos de entidad usando la clave canónica de navegación.
bool sameNavigationEntity(String observed, String target) =>
    navigationEntityKey(observed) == navigationEntityKey(target);

/// Indica si alguna etiqueta visible de [object] coincide con [entity].
bool objectNamesNavigationEntity(NanoUiObject object, String entity) =>
    sameNavigationEntity(object.label, entity) ||
    sameNavigationEntity(object.text, entity) ||
    sameNavigationEntity(object.description, entity);

/// Verifica si [object] es un toolbar o desciende de uno (máx. 4 niveles).
bool belongsToToolbar(ScreenGraph graph, NanoUiObject object) {
  if (object.role == SemanticRole.toolbar) return true;
  var ancestor = graph.parentOf(object.id);
  for (var depth = 0; depth < 4 && ancestor != null; depth++) {
    if (ancestor.role == SemanticRole.toolbar) return true;
    ancestor = graph.parentOf(ancestor.id);
  }
  return false;
}

/// Verifica si [object] o uno de sus ancestros cercanos es editable.
bool belongsToEditable(ScreenGraph graph, NanoUiObject object) {
  var candidate = object;
  for (var depth = 0; depth < 4; depth++) {
    if (candidate.editable || candidate.isEditableRole) return true;
    final parent = graph.parentOf(candidate.id);
    if (parent == null) return false;
    candidate = parent;
  }
  return candidate.editable || candidate.isEditableRole;
}

/// Detecta estado `selected`/`checked` en ancestros (4) o descendientes (2).
bool hasSelectionInChain(ScreenGraph graph, NanoUiObject object) {
  var current = object;
  for (var depth = 0; depth < 4; depth++) {
    if (current.selected || current.checked) return true;
    final parent = graph.parentOf(current.id);
    if (parent == null) break;
    current = parent;
  }
  if (current.selected || current.checked) return true;

  var frontier = <NanoUiObject>[object];
  final visited = <String>{object.id};
  for (var depth = 0; depth < 2 && frontier.isNotEmpty; depth++) {
    final next = <NanoUiObject>[];
    for (final candidate in frontier) {
      for (final child in graph.childrenOf(candidate.id)) {
        if (!visited.add(child.id)) continue;
        if (child.selected || child.checked) return true;
        next.add(child);
      }
    }
    frontier = next;
  }
  return false;
}

/// Indica si [outer] contiene geométricamente a [inner].
bool boundsContain(NanoBounds outer, NanoBounds inner) =>
    outer.left <= inner.left &&
    outer.top <= inner.top &&
    outer.right >= inner.right &&
    outer.bottom >= inner.bottom;

/// Especificidad del selector: texto exacto > descripción > resourceId.
int entitySelectorStrength(String selector) {
  if (selector.contains(';text=')) return 3;
  if (selector.contains(';desc=')) return 2;
  if (selector.contains(';id=')) return 1;
  return 0;
}
