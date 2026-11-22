/// Navegador puro orientado al estado objetivo.
library;

import '../memory/verified_transition_memory.dart';
import '../perception/current_situation.dart';
import '../perception/semantic/screen_graph.dart';
import '../perception/surface_resolvers.dart';
import 'entity_grounding.dart';
import 'navigation_decision.dart';
import 'navigation_fallback_policy.dart';
import 'navigation_goal.dart';
import 'situation_diff.dart';

/// Observa un [CurrentSituation] ya clasificado y decide como máximo una acción.
/// No ejecuta IO, no modifica estado y no produce secuencias procedurales.
final class GoalDirectedNavigator {
  const GoalDirectedNavigator();

  static const _actionResolver = ActionSurfaceResolver();

  /// Evalúa la diferencia con [goal] y devuelve a lo sumo una transición grounded.
  NavigationDecision decide(
    CurrentSituation current,
    NavigationGoal goal, {
    VerifiedTransitionMemory? memory,
  }) {
    final observed = groundTargetEntityFromToolbar(current, goal.targetEntity);
    final diff = SituationDiff.between(observed, goal);
    if (diff.matchesTarget) return NavigationDecision.arrived(diff);

    final pkgDiff = diff.differences.firstWhere(
      (d) => d.dimension == SituationDimension.packageName,
    );
    if (pkgDiff.comparison == SituationComparison.mismatch) {
      return NavigationDecision.act(
        diff: diff,
        action: NavigationAction.launchPackage(goal.targetPackage),
        reason: 'paquete actual distinto del destino',
      );
    }
    if (pkgDiff.comparison == SituationComparison.unknown) {
      return NavigationDecision.needsMoreEvidence(
        diff,
        'paquete actual no observable',
        permitsPerceptionEscalation: false,
      );
    }

    final targetEntity = goal.targetEntity;
    if (targetEntity == null) {
      return NavigationDecision.needsMoreEvidence(
        diff,
        'no existe una transición universal para la superficie solicitada',
      );
    }
    final graph = observed.structuralEvidence;

    if (observed.surfaceKind == CurrentSurfaceKind.dialog) {
      return _decideDialogTransition(graph, diff);
    }

    final conversationHome = _actionResolver.resolve(
      graph,
      kind: 'conversations',
    );
    if (conversationHome != null) {
      return NavigationDecision.act(
        diff: diff,
        action: NavigationAction.tap(conversationHome.selector),
        reason: 'sección de conversaciones visible y no seleccionada',
      );
    }

    final targetSelectors = resolveActionableEntitySelectors(
      observed,
      targetEntity,
    );
    if (targetSelectors.length == 1) {
      return NavigationDecision.act(
        diff: diff,
        action: NavigationAction.tap(targetSelectors.single),
        reason: 'entidad objetivo accionable y observada',
      );
    }
    if (targetSelectors.length > 1) {
      return NavigationDecision.needsMoreEvidence(
        diff,
        'entidad objetivo ambigua en la superficie actual',
        permitsPerceptionEscalation: false,
      );
    }

    final entityPresent = isEntityPresentButNotActionable(
      observed,
      targetEntity,
    );
    if (entityPresent) {
      final confirm = _actionResolver.resolve(graph, kind: 'confirm');
      if (confirm != null) {
        return NavigationDecision.act(
          diff: diff,
          action: NavigationAction.tap(confirm.selector),
          reason: 'entidad ya seleccionada; confirmación de la selección',
        );
      }
      final message = _actionResolver.resolve(graph, kind: 'message');
      if (message != null) {
        return NavigationDecision.act(
          diff: diff,
          action: NavigationAction.tap(message.selector),
          reason: 'acción de mensaje observada hacia el contacto',
        );
      }
    }

    final fallbackDecision = decideNavigationFallback(
      observed: observed,
      goal: goal,
      diff: diff,
      graph: graph,
      targetEntity: targetEntity,
      entityPresent: entityPresent,
      memory: memory,
    );
    if (fallbackDecision != null) return fallbackDecision;

    return NavigationDecision.needsMoreEvidence(
      diff,
      'sin acción grounded que reduzca la diferencia',
    );
  }

  NavigationDecision _decideDialogTransition(
    ScreenGraph graph,
    SituationDiff diff,
  ) {
    final dismissAction = _actionResolver.resolve(graph, kind: 'dismiss');
    if (dismissAction != null) {
      return NavigationDecision.act(
        diff: diff,
        action: NavigationAction.tap(dismissAction.selector),
        reason: 'diálogo transitorio; cierre observable y reversible',
      );
    }
    final dialogBack = _actionResolver.resolve(graph, kind: 'back');
    if (dialogBack != null) {
      return NavigationDecision.act(
        diff: diff,
        action: NavigationAction.tap(dialogBack.selector),
        reason: 'diálogo transitorio; retroceso observable',
      );
    }
    return NavigationDecision.act(
      diff: diff,
      action: NavigationAction.back(),
      reason: 'diálogo transitorio sin cierre único; retroceso acotado',
    );
  }
}
