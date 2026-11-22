/// Resolvedor directo (0 LLM) de campos editables visibles en el [ScreenGraph].
library;

import 'semantic/nano_ui_object.dart';
import 'semantic/screen_graph.dart';
import 'surface_profiles.dart';
import 'surface_resolver_types.dart';

/// Encuentra un nodo editable real para escribir (compositor, buscador o campo).
///
/// La intención ([InputSurfaceKind]) filtra los campos antes de priorizarlos:
/// una búsqueda no escribe en el compositor ni un mensaje en el buscador.
class InputSurfaceResolver {
  const InputSurfaceResolver({
    SurfaceProfileSource profiles = const SurfaceProfileRegistry(),
    SurfaceHealerFallback? healer,
  }) : _profiles = profiles,
       _healer = healer;

  final SurfaceProfileSource _profiles;
  final SurfaceHealerFallback? _healer;

  /// Resuelve el campo editable más adecuado en [graph] para [kind].
  ResolvedSurface? resolve(
    ScreenGraph graph, {
    InputSurfaceKind kind = InputSurfaceKind.any,
  }) {
    // Un snapshot truncado invalida conclusiones negativas, pero no una
    // superficie positiva ya observada; el ejecutor re-verifica unicidad luego.
    final editables = graph.objects
        .where((o) => o.visible && o.editable)
        .toList(growable: false);
    if (editables.isEmpty) return null;

    final profiles = _profiles.resolve(graph.package, _elementKindFor(kind));
    for (final profile in profiles) {
      final candidates = editables
          .where((o) => _matchesKind(o, kind, profile))
          .toList(growable: false);
      if (candidates.isEmpty) continue;

      for (final o in candidates) {
        if (o.focused) {
          return ResolvedSurface(
            o,
            surfaceSelectorFor(o),
            'focused editable (${profile.sourceProfileId})',
          );
        }
      }
      for (final o in candidates) {
        if (profile.matchesRole(o.role)) {
          return ResolvedSurface(
            o,
            surfaceSelectorFor(o),
            '${o.role.name} role (${profile.sourceProfileId})',
          );
        }
      }
      final o = candidates.first;
      return ResolvedSurface(
        o,
        surfaceSelectorFor(o),
        'matching editable (${profile.sourceProfileId})',
      );
    }

    // Fallback para buscadores sin resourceId ni hint tras abrir búsqueda explícitamente.
    if (kind == InputSurfaceKind.search &&
        editables.length == 1 &&
        editables.single.focused) {
      final o = editables.single;
      return ResolvedSurface(
        o,
        surfaceSelectorFor(o),
        'único campo enfocado (búsqueda)',
      );
    }

    final activeHealer = _healer ?? globalSurfaceAutoHealer;
    if (activeHealer != null) {
      final healed = activeHealer.tryHealInput(graph, kind: kind);
      if (healed != null) return healed;
    }
    return null;
  }

  bool _matchesKind(
    NanoUiObject object,
    InputSurfaceKind kind,
    ResolvedSurfaceProfile profile,
  ) {
    if (kind == InputSurfaceKind.any) return true;
    final hay =
        '${object.text} ${object.description} ${object.label} '
                '${object.resourceId} ${object.nativeClass}'
            .toLowerCase();
    return profile.matchesRole(object.role) || profile.matchesTerms(hay);
  }

  SurfaceElementKind _elementKindFor(InputSurfaceKind kind) => switch (kind) {
    InputSurfaceKind.any => SurfaceElementKind.anyInput,
    InputSurfaceKind.message => SurfaceElementKind.messageInput,
    InputSurfaceKind.search => SurfaceElementKind.searchInput,
  };
}
