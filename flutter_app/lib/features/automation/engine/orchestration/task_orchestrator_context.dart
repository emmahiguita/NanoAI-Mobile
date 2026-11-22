part of 'task_orchestrator.dart';

/// Captura de contexto de decisión, autorización de journal, reintentos y
/// cierre durable de cada paso del [TaskOrchestrator].
extension _TaskOrchestratorContext on TaskOrchestrator {
  Future<({TaskStepResult? denied, ExecutionJournalEntry? intent})>
  _authorizeJournalIntent({
    required SemanticActionDefinition definition,
    required ExecutionJournalEntry plannedEntry,
    required bool confirmedStep,
    required ExecutionJournalEntry? resumedEntry,
  }) async {
    final journal = _journal;
    if (!definition.irreversible) {
      await journal?.save(plannedEntry);
      return (denied: null, intent: null);
    }
    if (journal == null) {
      return (
        denied: const TaskStepResult(
          status: TaskStepStatus.denied,
          reason: 'acción irreversible bloqueada: no hay journal durable disponible',
          failureKind: TaskFailureKind.terminal,
        ),
        intent: null,
      );
    }
    try {
      ExecutionJournalEntry? intent;
      if (confirmedStep) {
        intent = resumedEntry;
      } else {
        await journal.save(plannedEntry);
        if (!definition.requiresConfirmation) {
          intent = plannedEntry.copyWith(
            status: ExecutionJournalStatus.authorized,
            verificationState: 'política satisfecha; acción aún no iniciada',
            timestamp: DateTime.now().toUtc(),
          );
          await journal.save(intent);
        }
      }
      if (confirmedStep && intent == null) {
        return (
          denied: const TaskStepResult(
            status: TaskStepStatus.denied,
            reason: 'la confirmación no produjo una intención durable autorizada',
            failureKind: TaskFailureKind.terminal,
          ),
          intent: null,
        );
      }
      return (denied: null, intent: intent);
    } on Object catch (error) {
      return (
        denied: TaskStepResult(
          status: TaskStepStatus.denied,
          reason:
              'acción irreversible bloqueada antes de ejecutar: journal no disponible ($error)',
          failureKind: TaskFailureKind.terminal,
        ),
        intent: null,
      );
    }
  }

  Future<({TaskStepResult result, int replans})> _executeStepWithRetries({
    required TaskStep step,
    required SemanticActionDefinition definition,
    required AutomationRun activeRun,
    required AutomationContext decisionContext,
    required ExecutionJournalEntry decisionJournal,
    required Map<TaskValueId, TaskValue> values,
    required AutomationConversationSnapshot conversation,
    required String planSignature,
    required int stepIndex,
    required String? confirmedActionSignature,
    required ExecutionJournalEntry? executionIntent,
    required int replans,
  }) async {
    var result = await _runStep(
      step,
      decisionContext,
      navigationHistory: activeRun.navigationHistory,
      executionIntent: executionIntent,
      confirmedActionSignature: confirmedActionSignature,
    );
    if (result.status == TaskStepStatus.needsConfirmation &&
        result.pendingActionSignature != null) {
      result = TaskStepResult(
        status: result.status,
        reason: result.reason,
        failureKind: result.failureKind,
        pendingActionSignature: result.pendingActionSignature,
        confirmation: ActionConfirmation(
          executionId: activeRun.executionId,
          planSignature: planSignature,
          stepIndex: stepIndex,
          stepId: step.id,
          actionSignature: result.pendingActionSignature!,
        ),
      );
      activeRun.waitForConfirmation(result.confirmation!);
    }

    var attempts = 1;
    var currentReplans = replans;
    final navigationStep = step.semanticAction == 'openConversation';
    final attemptLimit = navigationStep
        ? activeRun.navigationHistory.budget.maxNavigationSteps + 1
        : maxAttemptsPerStep;

    while (!result.isCompleted &&
        result.isRecoverable &&
        definition.replayPolicy == SemanticReplayPolicy.safeReplace &&
        attempts < attemptLimit &&
        (navigationStep || currentReplans < maxReplansPerTask)) {
      try {
        activeRun.cancellation.throwIfCancelled();
      } on ExecutionCancelled {
        result = const TaskStepResult(
          status: TaskStepStatus.failed,
          reason: 'cancelado por el usuario durante recuperación',
          failureKind: TaskFailureKind.terminal,
        );
        break;
      }
      if (!navigationStep) currentReplans++;
      attempts++;
      final retryContext = await _captureDecisionContext(
        run: activeRun,
        step: step,
        values: values,
        conversation: conversation,
        journalEntry: decisionJournal,
      );
      final next = await _runStep(
        step,
        retryContext,
        navigationHistory: activeRun.navigationHistory,
      );
      if (!navigationStep && next.reason == result.reason && !next.isCompleted) {
        result = next;
        break;
      }
      result = next;
    }
    return (result: result, replans: currentReplans);
  }
}
