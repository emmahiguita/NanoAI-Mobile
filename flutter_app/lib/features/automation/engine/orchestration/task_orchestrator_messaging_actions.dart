part of 'task_orchestrator.dart';

/// Acciones de llenado de campos genéricos y envío irreversible de mensajes
/// bajo validación estricta de [CommitGuard].
extension _TaskOrchestratorMessagingActions on TaskOrchestrator {
  /// Escribe [goal.uiText] en un único campo editable resuelto estructuralmente.
  Future<TaskStepResult> _fillElement(
    AutomationContext context,
    AutomationConversationSnapshot goal, {
    String? confirmedActionSignature,
  }) async {
    final mayUseSoleEditable =
        goal.uiTarget.isEmpty && goal.uiActionTarget.isNotEmpty;
    if (goal.uiText.isEmpty || (goal.uiTarget.isEmpty && !mayUseSoleEditable)) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin campo UI o texto objetivo en la orden',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final situation = context.perception.situation;
    if (!context.perception.isObserved || situation == null) {
      return TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason:
            context.perception.reason ??
            'sin situación estructural para resolver el campo',
        failureKind: TaskFailureKind.terminal,
      );
    }
    const inputResolver = EntityInputSurfaceResolver();
    final candidates = mayUseSoleEditable
        ? inputResolver.resolveSoleEditable(
            situation.structuralEvidence,
            packageName: situation.packageName,
          )
        : inputResolver.resolve(
            situation.structuralEvidence,
            goal.uiTarget,
            packageName: situation.packageName,
          );
    final fieldLabel = mayUseSoleEditable
        ? 'único campo editable'
        : 'campo "${goal.uiTarget}"';
    if (candidates.isEmpty) {
      return TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: '$fieldLabel no visible o sin selector estable',
        failureKind: TaskFailureKind.terminal,
      );
    }
    if (candidates.length != 1) {
      return TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason:
            '$fieldLabel ambiguo: ${candidates.length} editables coinciden',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final write = _writeText;
    if (write == null) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin fuente de escritura UI',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final action = await write(
      candidates.single.selector,
      goal.uiText,
      confirmedActionSignature: confirmedActionSignature,
      semanticAction: 'fillElement',
    );
    return _stepFromAction(
      action,
      completedReason: '$fieldLabel escrito y verificado exactamente',
      recoverable: true,
    );
  }

  /// Ejecuta el envío irreversible de un mensaje tras capturar y revalidar
  /// el ContextLock; el tap ocurre una única vez (sin reintento automático).
  Future<TaskStepResult> _sendMessage(
    AutomationConversationSnapshot goal, {
    required String executionId,
    String? confirmedActionSignature,
    ExecutionJournalEntry? executionIntent,
  }) async {
    final guard = _commitGuard;
    final tap = _tap;
    if (guard == null || tap == null) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin ContextGuard/observación para envío irreversible',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final captured = await guard.capture(
      conversation: goal.target,
      draft: goal.draft,
    );
    if (!captured.ready) {
      return TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'context lock rechazó el envío: ${captured.reason}',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final context = captured.context!;
    final locked = await guard.revalidate(context);
    if (!locked.ready) {
      return TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'contexto cambió antes de enviar: ${locked.reason}',
        failureKind: TaskFailureKind.terminal,
      );
    }

    // ACT ONCE: nunca se reintenta el tap de envío automáticamente.
    final action = await tap(
      context.sendSelector,
      confirmedActionSignature: confirmedActionSignature,
      semanticAction: 'sendMessage',
      executionId: executionId,
      executionIntent: executionIntent,
    );
    if (!action.completed) {
      return _stepFromAction(
        action,
        completedReason: 'botón de envío pulsado',
        recoverable: false,
      );
    }
    final evidence = await guard.verifyAfterDispatch(context);
    return switch (evidence.status) {
      SendEvidenceStatus.localSendVerified => TaskStepResult(
        status: TaskStepStatus.completed,
        reason:
            'envío local verificado: ${evidence.reason}; entrega remota desconocida',
      ),
      SendEvidenceStatus.dispatchedUnverified => TaskStepResult(
        status: TaskStepStatus.completedUnverified,
        reason: evidence.reason,
      ),
      SendEvidenceStatus.outcomeUnknown ||
      SendEvidenceStatus.contextChanged ||
      SendEvidenceStatus.incompleteEvidence ||
      SendEvidenceStatus.notExecuted => TaskStepResult(
        status: TaskStepStatus.outcomeUnknown,
        reason: evidence.reason,
        failureKind: TaskFailureKind.terminal,
      ),
    };
  }
}
