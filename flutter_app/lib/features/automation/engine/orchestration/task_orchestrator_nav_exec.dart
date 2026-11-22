part of 'task_orchestrator.dart';

/// Ejecución física de una decisión de navegación y registro en historial.
///
/// Qué hace: traduce [NavigationDecision] (`launchPackage`, `tap`, `write`,
/// `back`, `scroll`) al adaptador correspondiente y registra el intento en
/// [NavigationHistory] solo si la acción fue aceptada por el adaptador.
/// Cómo funciona: devuelve `failed` recuperable cuando `completed` exige
/// reobservación de pantalla, u `outcomeUnknown` si se despachó sin transición
/// verificable.
/// Por qué existe: aísla el despacho de acciones de navegación del resto de
/// pasos de [TaskOrchestrator].
extension _TaskOrchestratorNavExec on TaskOrchestrator {
  Future<TaskStepResult> _executeNavigationDecision(
    NavigationDecision decision, {
    required CurrentSituation current,
    required NavigationGoal goal,
    required NavigationHistory navigationHistory,
    required String executionId,
    String? confirmedActionSignature,
  }) async {
    final action = decision.action!;
    final TaskActionResult result;
    switch (action.kind) {
      case NavigationActionKind.launchPackage:
        final launch = _launchApp;
        if (launch == null) {
          return const TaskStepResult(
            status: TaskStepStatus.needsMoreEvidence,
            reason: 'sin fuente para abrir el paquete decidido',
            failureKind: TaskFailureKind.terminal,
          );
        }
        result = await launch(
          action.packageName!,
          confirmedActionSignature: confirmedActionSignature,
          semanticAction: 'openConversation',
        );
      case NavigationActionKind.tap:
        final tap = _tap;
        if (tap == null) {
          return const TaskStepResult(
            status: TaskStepStatus.needsMoreEvidence,
            reason: 'sin fuente de tap para la decisión de navegación',
            failureKind: TaskFailureKind.terminal,
          );
        }
        result = await tap(
          action.selector!,
          confirmedActionSignature: confirmedActionSignature,
          semanticAction: 'openConversation',
          executionId: executionId,
        );
      case NavigationActionKind.write:
        final write = _writeText;
        if (write == null) {
          return const TaskStepResult(
            status: TaskStepStatus.needsMoreEvidence,
            reason: 'sin fuente de escritura para la decisión de navegación',
            failureKind: TaskFailureKind.terminal,
          );
        }
        result = await write(
          action.selector!,
          action.text!,
          confirmedActionSignature: confirmedActionSignature,
          semanticAction: 'openConversation',
        );
      case NavigationActionKind.back:
        final back = _back;
        if (back == null) {
          return const TaskStepResult(
            status: TaskStepStatus.needsMoreEvidence,
            reason: 'sin fuente de back para la decisión de navegación',
            failureKind: TaskFailureKind.terminal,
          );
        }
        result = await back(
          confirmedActionSignature: confirmedActionSignature,
          semanticAction: 'openConversation',
        );
      case NavigationActionKind.scroll:
        final swipe = _swipe;
        if (swipe == null) {
          return const TaskStepResult(
            status: TaskStepStatus.needsMoreEvidence,
            reason: 'sin fuente de desplazamiento para la decisión',
            failureKind: TaskFailureKind.terminal,
          );
        }
        result = await swipe(
          action.scrollDirection == ScrollDirection.up ? 'up' : 'down',
        );
    }

    // Solo contabilizar en navigationHistory acciones aceptadas por el adaptador.
    if (result.status == TaskActionStatus.completed ||
        result.status == TaskActionStatus.completedUnverified ||
        result.status == TaskActionStatus.outcomeUnknown) {
      navigationHistory.recordAttempted(
        situation: current,
        goal: goal,
        decision: decision,
      );
    }

    if (result.status == TaskActionStatus.completed) {
      return TaskStepResult(
        status: TaskStepStatus.failed,
        reason: '${decision.reason}; acción ejecutada, requiere nueva observación',
        failureKind: TaskFailureKind.recoverable,
      );
    }
    if (result.status == TaskActionStatus.completedUnverified) {
      return TaskStepResult(
        status: TaskStepStatus.outcomeUnknown,
        reason:
            '${decision.reason}; la acción fue despachada sin transición verificable',
        failureKind: TaskFailureKind.terminal,
      );
    }
    return _stepFromAction(
      result,
      completedReason: 'decisión de navegación ejecutada',
      recoverable: true,
    );
  }

  /// Recupera navegación cuando no aparece el icono de búsqueda (primero UI back,
  /// luego back del sistema solo si el package activo coincide con la app).
  Future<TaskStepResult> _recoverMissingSearchIcon(
    AutomationConversationSnapshot goal,
    Future<String?> Function(String kind) resolveAction,
    TaskTap tap,
  ) async {
    final uiBack = await resolveAction('back');
    if (uiBack != null && uiBack.isNotEmpty) {
      final backed = await tap(uiBack, semanticAction: 'writeQuery');
      if (backed.status == TaskActionStatus.completed) {
        return const TaskStepResult(
          status: TaskStepStatus.failed,
          reason:
              'superficie interna sin búsqueda; botón atrás ejecutado, reintentar',
          failureKind: TaskFailureKind.recoverable,
        );
      }
    }
    final expectedPackage = goal.appName.isEmpty
        ? ''
        : await _resolveAppPackage?.call(goal.appName) ?? '';
    final situation = _currentSituationSource == null
        ? null
        : await _currentSituationSource();
    final activePackage = situation?.packageName ?? '';
    final back = _back;
    if (back != null &&
        expectedPackage.isNotEmpty &&
        activePackage == expectedPackage) {
      final backed = await back(semanticAction: 'writeQuery');
      if (backed.status == TaskActionStatus.completed) {
        return const TaskStepResult(
          status: TaskStepStatus.failed,
          reason:
              'superficie interna sin búsqueda; atrás ejecutado, reintentar',
          failureKind: TaskFailureKind.recoverable,
        );
      }
    }
    return const TaskStepResult(
      status: TaskStepStatus.failed,
      reason: 'sin superficie de búsqueda',
      failureKind: TaskFailureKind.recoverable,
    );
  }
}
