/// Reglas de coincidencia exacta y construcción de selectores para acciones
/// de navegación (`back`, `dismiss`, `overflow`, `conversations`, `confirm`, `message`, `skipAd`).
library;

import 'semantic/nano_ui_object.dart';
import 'semantic/screen_graph.dart';
import 'surface_profiles.dart';
import 'surface_resolver_types.dart';

/// Conjunto único de acciones de navegación que exigen coincidencia exacta y unicidad de tap.
const Set<String> navigationActionKinds = {
  'back',
  'dismiss',
  'overflow',
  'conversations',
  'confirm',
  'message',
  'skipAd',
};

const Map<String, Set<String>> _navigationResourceIds = {
  'back': {
    'back', 'back_button', 'toolbar_back', 'navigation_back',
    'navigate_up', 'action_bar_up', 'up', 'arrow_back', 'btn_back',
  },
  'dismiss': {'close', 'close_button', 'dismiss', 'cancel', 'cancel_button'},
  'overflow': {
    'menu', 'menu_button', 'menuitem_overflow', 'overflow',
    'overflow_menu', 'more_options', 'action_overflow',
  },
  'confirm': {
    'next', 'next_button', 'confirm', 'confirm_button',
    'done', 'btn_next', 'button_next',
  },
  'message': {'message', 'message_button', 'chat', 'send_message', 'btn_message'},
  'skipAd': {'skip_ad', 'skipad', 'skip_ad_button', 'ad_skip', 'skip'},
};

/// Verifica coincidencia exacta por etiqueta (incluyendo badges tipo `Chats, 9 notificaciones`) o `resourceId`.
bool matchesExactNavigationAction(
  NanoUiObject object,
  ResolvedSurfaceProfile profile,
  String kind,
) {
  for (final value in [object.label, object.text, object.description]) {
    for (final candidate in _navigationEvidenceVariants(value)) {
      if (profile.matchesExactTerm(candidate)) return true;
    }
  }
  final resource = object.resourceId.toLowerCase().split('/').last;
  return _navigationResourceIds[kind]?.contains(resource) ?? false;
}

/// Agrupa nodos por su ancestro clicable real y conserva el ancla con selector más fuerte.
List<NanoUiObject> uniqueNavigationAnchors(
  ScreenGraph graph,
  List<NanoUiObject> anchors,
) {
  final byTapTarget = <String, NanoUiObject>{};
  for (final anchor in anchors) {
    final tapTarget = _tapTarget(graph, anchor);
    if (tapTarget == null) continue;
    final existing = byTapTarget[tapTarget.id];
    if (existing == null || _selectorStrength(anchor) > _selectorStrength(existing)) {
      byTapTarget[tapTarget.id] = anchor;
    }
  }
  return List.unmodifiable(byTapTarget.values);
}

/// Genera un selector canónico para navegación, evitando `id=` cuando el `resourceId` se repite en la barra.
String? buildNavigationSelector(ScreenGraph graph, NanoUiObject object) {
  final parts = <String>[
    if (object.packageName.isNotEmpty) 'pkg=${object.packageName}',
  ];
  final resourceId = object.resourceId.trim();
  final uniqueResource =
      resourceId.isNotEmpty &&
      !resourceId.contains(';') &&
      graph.objects
              .where((c) => c.visible && c.enabled && c.resourceId == resourceId)
              .length ==
          1;
  if (uniqueResource) {
    parts.add('id=$resourceId');
  } else {
    final identities = <(String, String)>[
      ('desc', object.description),
      ('text', object.text),
      ('text', object.label),
    ];
    for (final identity in identities) {
      final value = identity.$2.trim();
      if (value.isEmpty || value.contains(';')) continue;
      parts.add('${identity.$1}=$value');
      break;
    }
  }
  if (parts.length == (object.packageName.isEmpty ? 0 : 1)) return null;
  return parts.join(';');
}

/// Comprueba si el nodo, algún ancestro o algún descendiente cercano ya está seleccionado/marcado.
bool isSelectedInNavigationChain(ScreenGraph graph, NanoUiObject object) {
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
  for (var depth = 0; depth < 4 && frontier.isNotEmpty; depth++) {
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

Iterable<String> _navigationEvidenceVariants(String value) sync* {
  final normalized = normalizeSurfaceText(value);
  if (normalized.isEmpty) return;
  yield normalized;

  final firstSegment = normalized.split(RegExp(r'[,;|•·]')).first.trim();
  if (firstSegment.isNotEmpty && firstSegment != normalized) {
    yield firstSegment;
  }

  final withoutBadge = normalized
      .replaceFirst(
        RegExp(r'\s+\d+\s*(?:notificaciones?|notifications?|mensajes?|messages?|sin leer|unread)?\s*$'),
        '',
      )
      .trim();
  if (withoutBadge.isNotEmpty && withoutBadge != normalized) {
    yield withoutBadge;
  }
}

NanoUiObject? _tapTarget(ScreenGraph graph, NanoUiObject anchor) {
  var current = anchor;
  for (var depth = 0; depth < 5; depth++) {
    if (current.visible && current.enabled && current.clickable) return current;
    final parent = graph.parentOf(current.id);
    if (parent == null) return null;
    current = parent;
  }
  return null;
}

int _selectorStrength(NanoUiObject object) {
  if (object.resourceId.isNotEmpty) return 4;
  if (object.description.isNotEmpty) return 3;
  if (object.text.isNotEmpty) return 2;
  if (object.label.isNotEmpty) return 1;
  return 0;
}
