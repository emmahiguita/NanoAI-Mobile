/// Resolvedor de botones de acción semántica (enviar, buscar, adjuntar, navegación).
library;

import 'action_navigation_matching.dart';
import 'input_surface_resolver.dart';
import 'semantic/screen_graph.dart';
import 'surface_profiles.dart';
import 'surface_resolver_types.dart';

/// Encuentra el botón de acción semántica asociado al input o navegación activa.
///
/// Prioriza el botón perteneciente al paquete activo y, cuando existe un input
/// resuelto, prefiere el candidato más cercano geométricamente al compositor/buscador.
class ActionSurfaceResolver {
  const ActionSurfaceResolver({
    SurfaceProfileSource profiles = const SurfaceProfileRegistry(),
    SurfaceHealerFallback? healer,
  }) : _profiles = profiles,
       _healer = healer;

  final SurfaceProfileSource _profiles;
  final SurfaceHealerFallback? _healer;

  /// Resuelve el botón correspondiente a [kind] dentro de [graph].
  ResolvedSurface? resolve(ScreenGraph graph, {String kind = 'send'}) {
    final elementKind = _elementKindFor(kind);
    if (elementKind == null) return null;

    final navigationAction = navigationActionKinds.contains(kind);
    final graphPackage = graph.package.trim().toLowerCase();
    final profiles = _profiles.resolve(graph.package, elementKind);

    for (final profile in profiles) {
      final buttons = graph.objects
          .where((o) {
            if (!o.visible || !o.enabled) return false;
            final objectPackage = o.packageName.trim().toLowerCase();
            if (graphPackage.isNotEmpty &&
                objectPackage.isNotEmpty &&
                objectPackage != graphPackage) {
              return false;
            }
            final matchesRole = profile.matchesRole(o.role);
            if (!matchesRole && !(profile.allowClickableContainer && o.clickable)) {
              return false;
            }
            if (navigationAction) {
              if (isSelectedInNavigationChain(graph, o)) return false;
              return matchesExactNavigationAction(o, profile, kind);
            }
            final hay = '${o.label} ${o.text} ${o.description} ${o.resourceId}'
                .toLowerCase();
            return profile.matchesTerms(hay);
          })
          .toList(growable: false);
      if (buttons.isEmpty) continue;

      final candidates = navigationAction
          ? uniqueNavigationAnchors(graph, buttons)
          : buttons;
      if (candidates.isEmpty || (navigationAction && candidates.length != 1)) {
        continue;
      }

      var best = candidates.first;
      var reason = 'action button ($kind, ${profile.sourceProfileId})';
      final input = InputSurfaceResolver(profiles: _profiles).resolve(
        graph,
        kind: kind == 'search'
            ? InputSurfaceKind.search
            : InputSurfaceKind.message,
      );
      if (input != null) {
        var bestDist = double.infinity;
        for (final b in candidates) {
          final d = b.bounds.distanceTo(input.object.bounds).toDouble();
          if (d < bestDist) {
            bestDist = d;
            best = b;
          }
        }
        reason = 'action button ($kind, ${profile.sourceProfileId}) near input';
      }
      final selector = navigationAction
          ? buildNavigationSelector(graph, best)
          : surfaceSelectorFor(best);
      if (selector == null) continue;
      return ResolvedSurface(best, selector, reason);
    }

    final activeHealer = _healer ?? globalSurfaceAutoHealer;
    if (activeHealer != null) {
      final healed = activeHealer.tryHealAction(graph, actionKind: kind);
      if (healed != null) return healed;
    }
    return null;
  }

  SurfaceElementKind? _elementKindFor(String kind) => switch (kind) {
    'send' => SurfaceElementKind.sendAction,
    'search' => SurfaceElementKind.searchAction,
    'back' => SurfaceElementKind.navigationBackAction,
    'dismiss' => SurfaceElementKind.navigationDismissAction,
    'overflow' => SurfaceElementKind.navigationOverflowAction,
    'conversations' => SurfaceElementKind.conversationHomeAction,
    'confirm' => SurfaceElementKind.confirmAction,
    'message' => SurfaceElementKind.messageAction,
    'skipAd' => SurfaceElementKind.skipAdAction,
    'attachment' => SurfaceElementKind.attachmentAction,
    'voice' => SurfaceElementKind.voiceRecordAction,
    _ => null,
  };
}
