part of 'task_orchestrator.dart';

/// Pasos UI de apertura de app y navegación hacia una conversación objetivo.
///
/// Qué hace: implementa `_openApp`, `_resolveMessagingApp` y `_openConversation`
/// verificando transiciones con [_transitionVerifier] y registrando memoria
/// confirmada en [_memory].
/// Cómo funciona: resuelve la app desde el objetivo o notificaciones reales,
/// consulta al navegador estructural ([_navigator]) y escala a percepción
/// visual acotada solo cuando el navegador estructural pide más evidencia.
/// Por qué existe: separa la navegación de conversaciones del despachador de
/// pasos para mantener los archivos debajo de 200 líneas.
extension _TaskOrchestratorOpenConversation on TaskOrchestrator {
  Future<TaskStepResult> _openApp(
    AutomationContext context,
    AutomationConversationSnapshot goal, {
    String? confirmedActionSignature,
  }) async {
    final notificationFailure = context.world.notificationFailure;
    if (goal.appName.isEmpty && notificationFailure != null) {
      return TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: notificationFailure,
        failureKind: TaskFailureKind.terminal,
      );
    }
    final app = _resolveMessagingApp(context, goal);
    if (app == null || app.isEmpty) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin app en el objetivo ni en notificaciones',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final launch = _launchApp;
    if (launch == null) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin fuente de launch',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final action = await launch(
      app,
      confirmedActionSignature: confirmedActionSignature,
      semanticAction: 'openApp',
    );
    return _stepFromAction(
      action,
      completedReason: 'app abierta',
      recoverable: true,
    );
  }

  /// Deriva el package real de mensajería desde el objetivo o notificaciones.
  String? _resolveMessagingApp(
    AutomationContext context,
    AutomationConversationSnapshot goal,
  ) {
    if (goal.appName.isNotEmpty) return goal.appName;
    if (goal.target.isEmpty) return null;
    for (final n in context.world.notifications) {
      if (n.packageName.isEmpty) continue;
      if (n.matchesRecipient(goal.target)) return n.packageName;
    }
    return null;
  }

  Future<TaskStepResult> _openConversation(
    AutomationContext context,
    AutomationConversationSnapshot goal, {
    required NavigationHistory navigationHistory,
    required String executionId,
    String? confirmedActionSignature,
  }) async {
    if (goal.target.isEmpty) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin conversación objetivo',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final resolveAppPackage = _resolveAppPackage;
    if (resolveAppPackage == null) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin catálogo para resolver el paquete de navegación',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final notificationFailure = context.world.notificationFailure;
    if (goal.appName.isEmpty && notificationFailure != null) {
      return TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: notificationFailure,
        failureKind: TaskFailureKind.terminal,
      );
    }
    final appReference = _resolveMessagingApp(context, goal);
    if (appReference == null || appReference.isEmpty) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin app grounded para la conversación objetivo',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final String? targetPackage;
    try {
      targetPackage = await resolveAppPackage(appReference);
    } on Object catch (error) {
      return TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'no se pudo resolver el paquete objetivo: $error',
        failureKind: TaskFailureKind.terminal,
      );
    }
    if (targetPackage == null || targetPackage.isEmpty) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'app objetivo ausente o ambigua en el catálogo instalado',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final current = context.perception.situation;
    if (!context.perception.isObserved || current == null) {
      return TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: context.perception.reason ??
            'situación actual ausente o sin evidencia estructural',
        failureKind: TaskFailureKind.terminal,
      );
    }

    final navGoal = NavigationGoal(
      targetPackage: targetPackage,
      targetSurface: CurrentSurfaceKind.editable,
      targetEntity: goal.target,
    );
    var decision = _navigator.decide(current, navGoal, memory: _memory);
    if (decision.status == NavigationDecisionStatus.needsMoreEvidence &&
        decision.permitsPerceptionEscalation) {
      final perceived = await _perceivedNavigationDecision(current, navGoal, decision);
      if (perceived != null) decision = perceived;
    }
    final transition = _transitionVerifier.verify(
      history: navigationHistory,
      current: current,
      goal: navGoal,
      decision: decision,
    );
    final previousEntry = navigationHistory.lastEntry;
    final memory = _memory;
    if (memory != null &&
        previousEntry != null &&
        (transition.status == NavigationTransitionStatus.changed ||
            transition.status == NavigationTransitionStatus.goalReached)) {
      memory.record(
        packageName: current.packageName,
        fromSurface: previousEntry.fromSurface,
        action: previousEntry.actionKind,
        resultingSurface: current.surfaceKind,
      );
    }
    final progress = navigationHistory.assess(
      situation: current,
      goal: navGoal,
      decision: decision,
      transitionUnchanged: transition.isUnchanged,
    );
    if (!progress.mayAct) {
      return TaskStepResult(
        status: TaskStepStatus.failed,
        reason: progress.reason,
        failureKind: TaskFailureKind.terminal,
      );
    }
    return switch (decision.status) {
      NavigationDecisionStatus.arrived => TaskStepResult(
          status: TaskStepStatus.completed,
          reason: '${decision.reason}; ${transition.reason}',
        ),
      NavigationDecisionStatus.needsMoreEvidence => TaskStepResult(
          status: TaskStepStatus.needsMoreEvidence,
          reason: '${decision.reason}; ${transition.reason}',
          failureKind: TaskFailureKind.terminal,
        ),
      NavigationDecisionStatus.act => _executeNavigationDecision(
          decision,
          current: current,
          goal: navGoal,
          navigationHistory: navigationHistory,
          executionId: executionId,
          confirmedActionSignature: confirmedActionSignature,
        ),
    };
  }
}
