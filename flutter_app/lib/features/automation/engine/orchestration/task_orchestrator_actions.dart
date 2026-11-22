part of 'task_orchestrator.dart';

extension _TaskOrchestratorActions on TaskOrchestrator {
  Future<TaskStepResult> _writeMessage(
    AutomationConversationSnapshot goal, {
    String? confirmedActionSignature,
  }) async {
    if (goal.draft.isEmpty) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin borrador de mensaje',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final resolve = _resolveInputSurfaceFor;
    final write = _writeText;
    if (resolve == null || write == null) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin fuente de escritura/observación de pantalla',
        failureKind: TaskFailureKind.terminal,
      );
    }
    // Resolver el compositor REAL en lugar de escribir en un selector vacío.
    final selector = await resolve('message');
    if (selector == null || selector.isEmpty) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin superficie de entrada editable visible',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final action = await write(
      selector,
      goal.draft,
      confirmedActionSignature: confirmedActionSignature,
      semanticAction: 'writeMessage',
    );
    return _stepFromAction(
      action,
      completedReason: 'mensaje escrito en superficie editable',
      recoverable: true,
    );
  }

  Future<TaskStepResult> _activateElement(
    AutomationContext context,
    AutomationConversationSnapshot goal, {
    String? confirmedActionSignature,
    ExecutionJournalEntry? executionIntent,
  }) async {
    final actionTarget = goal.uiActionTarget.isNotEmpty
        ? goal.uiActionTarget
        : goal.uiTarget;
    if (actionTarget.isEmpty) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin elemento UI objetivo en la orden',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final situation = context.perception.situation;
    if (!context.perception.isObserved || situation == null) {
      return TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason:
            context.perception.reason ??
            'sin situación estructural para resolver el elemento',
        failureKind: TaskFailureKind.terminal,
      );
    }
    var candidates = const EntityActionSurfaceResolver().resolve(
      situation.structuralEvidence,
      actionTarget,
    );
    String? perceptionSource;
    final perceptionBudget = _PerceptionStepBudget();
    if (candidates.isEmpty) {
      final perceived = await _perceivedActionSurface(
        situation,
        actionTarget,
        perceptionBudget,
      );
      if (perceived != null) {
        candidates = [perceived.$1];
        perceptionSource = perceived.$2;
      }
    }
    final tap = _tap;
    if (tap == null) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin fuente de interacción UI',
        failureKind: TaskFailureKind.terminal,
      );
    }

    // Un target de menú no existe en el árbol hasta abrir el overflow. Se
    // permite revelar UNA única superficie transitoria observada, se vuelve a
    // capturar el estado y recién entonces se resuelve el target final. El tap
    // de reveal usa política de navegación; nunca consume ni sustituye la
    // confirmación requerida por activateElement.
    if (candidates.isEmpty) {
      final overflow = const ActionSurfaceResolver().resolve(
        situation.structuralEvidence,
        kind: 'overflow',
      );
      final observe = _currentSituationSource;
      if (overflow != null && observe != null) {
        final revealed = await tap(
          overflow.selector,
          semanticAction: 'revealElement',
          executionId: context.execution.executionId,
        );
        if (!revealed.completed) {
          return _stepFromAction(
            revealed,
            completedReason: 'menú transitorio revelado',
            recoverable: false,
          );
        }
        final refreshed = await observe();
        if (refreshed != null &&
            refreshed.packageName == situation.packageName &&
            refreshed.hasStructuralEvidence) {
          candidates = const EntityActionSurfaceResolver().resolve(
            refreshed.structuralEvidence,
            actionTarget,
          );
          if (candidates.isEmpty) {
            final perceived = await _perceivedActionSurface(
              refreshed,
              actionTarget,
              perceptionBudget,
            );
            if (perceived != null) {
              candidates = [perceived.$1];
              perceptionSource = perceived.$2;
            }
          }
        }
      }
    }
    if (candidates.isEmpty) {
      return TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'elemento "$actionTarget" no visible o no accionable',
        failureKind: TaskFailureKind.terminal,
      );
    }
    if (candidates.length != 1) {
      return TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason:
            'elemento "$actionTarget" ambiguo: '
            '${candidates.length} destinos accionables',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final action = await tap(
      candidates.single.selector,
      confirmedActionSignature: confirmedActionSignature,
      semanticAction: 'activateElement',
      executionId: context.execution.executionId,
      executionIntent: executionIntent,
    );
    return _stepFromAction(
      action,
      completedReason:
          'elemento "$actionTarget" activado con transición verificada'
          '${perceptionSource == null ? '' : ' ($perceptionSource)'}',
      recoverable: false,
    );
  }
}
