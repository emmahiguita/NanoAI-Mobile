/// Resolución y anclaje de entidades objetivo dentro de [CurrentSituation].
///
/// Extrae selectores grounded no-editables, unifica múltiples nodos de una
/// misma fila física y detecta mensajes explícitos de búsqueda sin resultados.
library;

import '../perception/current_situation.dart';
import '../perception/semantic/nano_ui_object.dart';
import '../perception/semantic/screen_graph.dart';
import 'navigation_graph_queries.dart';

final RegExp _trailingPunctuation = RegExp(r'[.!?]+$');
final RegExp _multiSpace = RegExp(r'\s+');

const Set<String> _noResultMessages = {
  'no se encontraron resultados',
  'no se encontró ningún resultado',
  'no hay resultados',
  'sin resultados',
  'no results found',
  'no results',
  'no se encontraron contactos',
  'no se encontró ningún contacto',
  'no se encontraron chats',
  'no se encontró ningún chat',
  'no se encontraron conversaciones',
  'no se encontró ninguna conversación',
  'nothing found',
  'no matches found',
};

/// Ancla [targetEntity] si aparece visible en el toolbar como título actual.
CurrentSituation groundTargetEntityFromToolbar(
  CurrentSituation current,
  String? targetEntity,
) {
  if (current.entity != null || targetEntity == null) return current;
  final graph = current.structuralEvidence;
  for (final object in graph.objects) {
    if (!object.visible ||
        object.editable ||
        object.isEditableRole ||
        belongsToEditable(graph, object) ||
        object.evidence.isEmpty ||
        !objectNamesNavigationEntity(object, targetEntity) ||
        !belongsToToolbar(graph, object)) {
      continue;
    }
    return CurrentSituation(
      structuralEvidence: graph,
      surfaceKind: current.surfaceKind,
      classificationEvidence: current.classificationEvidence,
      entity: targetEntity,
      entityEvidence: [
        SituationEvidence(
          objectId: object.id,
          role: object.role,
          confidence: object.confidence,
          sources: object.evidence,
        ),
      ],
      observedAt: current.observedAt,
    );
  }
  return current;
}

/// Devuelve selectores grounded únicos para destinos clicables de [targetEntity].
List<String> resolveActionableEntitySelectors(
  CurrentSituation current,
  String targetEntity,
) {
  final graph = current.structuralEvidence;
  final selectorsByTapTarget = <String, String>{};
  final tapTargetById = <String, NanoUiObject>{};

  for (final object in graph.objects) {
    if (!object.visible ||
        object.editable ||
        object.isEditableRole ||
        !objectNamesNavigationEntity(object, targetEntity)) {
      continue;
    }
    var target = object;
    for (var depth = 0; depth < 8; depth++) {
      if (target.visible && target.enabled && target.clickable) break;
      final parent = graph.parentOf(target.id);
      if (parent == null) break;
      target = parent;
    }
    if (!target.visible || !target.enabled || !target.clickable) continue;
    if (hasSelectionInChain(graph, target)) continue;
    final selector = _entitySelectorFor(object, targetEntity);
    if (selector == null) continue;
    selectorsByTapTarget.putIfAbsent(target.id, () => selector);
    tapTargetById.putIfAbsent(target.id, () => target);
  }

  // Unifica destinos de tap de la misma fila física (p. ej. avatar y nombre).
  final finalSelectors = <String, String>{};
  for (final entry in selectorsByTapTarget.entries) {
    final target = tapTargetById[entry.key]!;
    var containerKey = entry.key;
    for (final other in selectorsByTapTarget.entries) {
      if (other.key == entry.key) continue;
      final otherTarget = tapTargetById[other.key]!;
      if (boundsContain(otherTarget.bounds, target.bounds)) {
        containerKey = other.key;
      }
    }
    final existing = finalSelectors[containerKey];
    if (existing == null ||
        entitySelectorStrength(entry.value) >
            entitySelectorStrength(existing)) {
      finalSelectors[containerKey] = entry.value;
    }
  }
  return List.unmodifiable(finalSelectors.values);
}

/// Indica si la entidad es visible pero no produjo ningún destino accionable.
bool isEntityPresentButNotActionable(
  CurrentSituation current,
  String targetEntity,
) {
  for (final object in current.structuralEvidence.objects) {
    if (!object.visible ||
        object.editable ||
        object.isEditableRole ||
        object.evidence.isEmpty ||
        !objectNamesNavigationEntity(object, targetEntity)) {
      continue;
    }
    return true;
  }
  return false;
}

/// Detecta mensajes explícitos de "sin resultados" en el grafo visible.
String? findExplicitNoResultsMessage(ScreenGraph graph) {
  for (final object in graph.objects) {
    if (!object.visible) continue;
    for (final raw in [object.text, object.description, object.label]) {
      final normalized = raw
          .trim()
          .replaceAll(_trailingPunctuation, '')
          .replaceAll(_multiSpace, ' ')
          .toLowerCase();
      if (_noResultMessages.contains(normalized)) return raw.trim();
    }
  }
  return null;
}

String? _entitySelectorFor(NanoUiObject object, String targetEntity) {
  if (sameNavigationEntity(object.text, targetEntity)) {
    return _groundedEntitySelector(object, 'text', object.text);
  }
  if (sameNavigationEntity(object.description, targetEntity)) {
    return _groundedEntitySelector(object, 'desc', object.description);
  }
  if (sameNavigationEntity(object.label, targetEntity)) {
    return _groundedEntitySelector(object, 'text', object.label);
  }
  return null;
}

String _groundedEntitySelector(
  NanoUiObject object,
  String identityKey,
  String identityValue,
) => <String>[
  if (object.packageName.isNotEmpty) 'pkg=${object.packageName}',
  if (object.resourceId.isNotEmpty) 'id=${object.resourceId}',
  '$identityKey=$identityValue',
  'editable=false',
].join(';');
