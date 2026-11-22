/// Política de respaldo para búsqueda, scroll, retroceso y memoria verificada.
///
/// Evalúa opciones de navegación cuando la entidad objetivo aún no es
/// directamente accionable en la superficie observada.
library;

import '../memory/verified_transition_memory.dart';
import '../perception/current_situation.dart';
import '../perception/semantic/screen_graph.dart';
import '../perception/surface_resolvers.dart';
import 'entity_grounding.dart';
import 'navigation_decision.dart';
import 'navigation_goal.dart';
import 'navigation_graph_queries.dart';
import 'situation_diff.dart';

const ActionSurfaceResolver _actionResolver = ActionSurfaceResolver();
const InputSurfaceResolver _inputResolver = InputSurfaceResolver();

/// Resuelve búsqueda, cierre transitorio, scroll, retroceso o sugerencias en memoria.
NavigationDecision? decideNavigationFallback({
  required CurrentSituation observed,
  required NavigationGoal goal,
  required SituationDiff diff,
  required ScreenGraph graph,
  required String targetEntity,
  required bool entityPresent,
  required VerifiedTransitionMemory? memory,
}) {
  final searchInput = _inputResolver.resolve(
    graph,
    kind: InputSurfaceKind.search,
  );
  if (searchInput != null) {
    if (sameNavigationEntity(searchInput.object.text, targetEntity)) {
      final absence = findExplicitNoResultsMessage(graph);
      return NavigationDecision.needsMoreEvidence(
        diff,
        absence == null
            ? 'búsqueda ya contiene la entidad pero el resultado no es accionable'
            : 'entidad "$targetEntity" no encontrada; evidencia visible: "$absence"',
        permitsPerceptionEscalation: absence == null,
      );
    }
    return NavigationDecision.act(
      diff: diff,
      action: NavigationAction.write(searchInput.selector, targetEntity),
      reason: 'campo de búsqueda observado',
    );
  }

  final dismissAction = _actionResolver.resolve(graph, kind: 'dismiss');
  if (dismissAction != null) {
    return NavigationDecision.act(
      diff: diff,
      action: NavigationAction.tap(dismissAction.selector),
      reason: 'superficie transitoria; cierre observable y reversible',
    );
  }

  if (observed.surfaceKind == CurrentSurfaceKind.collection &&
      !entityPresent) {
    return NavigationDecision.act(
      diff: diff,
      action: NavigationAction.scroll(ScrollDirection.down),
      reason: 'entidad no visible; desplazamiento para revelarla',
    );
  }

  final backAction = _actionResolver.resolve(graph, kind: 'back');
  if (backAction != null) {
    return NavigationDecision.act(
      diff: diff,
      action: NavigationAction.tap(backAction.selector),
      reason: 'superficie interna distinta; navegación atrás observada',
    );
  }
  if (observed.surfaceKind == goal.targetSurface) {
    return NavigationDecision.act(
      diff: diff,
      action: NavigationAction.back(),
      reason: 'identidad objetivo no demostrada en la superficie actual',
    );
  }

  final searchAction = _actionResolver.resolve(graph, kind: 'search');
  if (searchAction != null) {
    return NavigationDecision.act(
      diff: diff,
      action: NavigationAction.tap(searchAction.selector),
      reason: 'entrada de búsqueda observada',
    );
  }

  final suggestions =
      memory?.suggest(
        packageName: observed.packageName,
        fromSurface: observed.surfaceKind,
        targetSurface: goal.targetSurface,
      ) ??
      const <NavigationActionKind>[];
  for (final actionKind in suggestions) {
    final resolved = _groundedForAction(graph, actionKind, targetEntity);
    if (resolved == null) continue;
    return NavigationDecision.act(
      diff: diff,
      action: resolved,
      reason: 'recuperación sugerida por transiciones verificadas',
    );
  }
  return null;
}

NavigationAction? _groundedForAction(
  ScreenGraph graph,
  NavigationActionKind kind,
  String? targetEntity,
) {
  switch (kind) {
    case NavigationActionKind.back:
      final backAction = _actionResolver.resolve(graph, kind: 'back');
      return backAction == null
          ? NavigationAction.back()
          : NavigationAction.tap(backAction.selector);
    case NavigationActionKind.tap:
    case NavigationActionKind.launchPackage:
      return null;
    case NavigationActionKind.write:
      if (targetEntity == null) return null;
      final input = _inputResolver.resolve(
        graph,
        kind: InputSurfaceKind.search,
      );
      return input == null
          ? null
          : NavigationAction.write(input.selector, targetEntity);
    case NavigationActionKind.scroll:
      return NavigationAction.scroll(ScrollDirection.down);
  }
}
