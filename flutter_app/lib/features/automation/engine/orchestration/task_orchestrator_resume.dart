part of 'task_orchestrator.dart';

/// Resultado de validar precondiciones de arranque y confirmación de reanudación.
class _RunBootstrapState {
  const _RunBootstrapState({
    required this.startIndex,
    required this.validConfirmation,
    required this.resumedEntry,
  });

  final int startIndex;
  final bool validConfirmation;
  final ExecutionJournalEntry? resumedEntry;
}

/// Extension privada con la preparación de sesión, validación de journal y
/// reconstrucción de pasos observacionales al reanudar tras confirmación.
extension _TaskOrchestratorResume on TaskOrchestrator {
  Future<List<TaskStepResult>> _validateAndRunPlan(
    TaskPlan plan, {
    AutomationRun? run,
    ExecutionCancellationToken? cancel,
    ActionConfirmation? confirmation,
    String? executionId,
  }) async {
    final invalid = plan.validate();
    if (invalid != null) {
      return [TaskStepResult(status: TaskStepStatus.failed, reason: invalid)];
    }
    if (run != null &&
        (cancel != null || confirmation != null || executionId != null)) {
      return const [
        TaskStepResult(
          status: TaskStepStatus.failed,
          reason:
              'ownership ambiguo: AutomationRun no puede combinarse con estado legacy',
          failureKind: TaskFailureKind.terminal,
        ),
      ];
    }
    final activeRun =
        run ??
        AutomationRun(
          executionId: executionId ?? confirmation?.executionId ?? _newRunId(),
          goal: plan.goal,
          confirmation: confirmation,
          cancellation: cancel,
        );
    if (activeRun.goal != plan.goal) {
      return const [
        TaskStepResult(
          status: TaskStepStatus.failed,
          reason: 'AutomationRun y TaskPlan pertenecen a objetivos distintos',
          failureKind: TaskFailureKind.terminal,
        ),
      ];
    }
    return _runOrchestratedPlan(plan: plan, activeRun: activeRun);
  }

  /// Recupera el journal, bloquea commits concurrentes irreversibles sobre el
  /// mismo objetivo y valida la confirmación si el run es una reanudación.
  Future<({List<TaskStepResult>? earlyAbort, _RunBootstrapState? state})>
  _prepareRun({
    required TaskPlan plan,
    required List<TaskStep> ordered,
    required String planSignature,
    required String goalFingerprint,
    required AutomationRun activeRun,
    required ActionConfirmation? presentedConfirmation,
  }) async {
    final journal = _journal;
    if (journal != null) {
      await journal.recoverInterrupted();
      // Un resultado histórico incierto no bloquea; solo bloquea un commit
      // irreversible físicamente en curso para el mismo objetivo.
      final inFlight = (await journal.all()).where(
        (entry) =>
            entry.goalFingerprint == goalFingerprint &&
            entry.irreversible &&
            _isCommitInFlight(entry.status),
      );
      if (inFlight.isNotEmpty) {
        return (
          earlyAbort: const [
            TaskStepResult(
              status: TaskStepStatus.outcomeUnknown,
              reason:
                  'existe un commit irreversible todavía en curso para este objetivo; '
                  'no se inicia otra ejecución concurrente',
              failureKind: TaskFailureKind.terminal,
            ),
          ],
          state: null,
        );
      }
    }

    var validConfirmation = false;
    ExecutionJournalEntry? resumedEntry;
    final runId = activeRun.executionId;
    if (presentedConfirmation != null &&
        presentedConfirmation.executionId == runId &&
        presentedConfirmation.planSignature == planSignature &&
        presentedConfirmation.stepIndex >= 0 &&
        presentedConfirmation.stepIndex < ordered.length &&
        presentedConfirmation.stepId ==
            ordered[presentedConfirmation.stepIndex].id) {
      if (journal != null) {
        resumedEntry = await journal.consumeConfirmation(presentedConfirmation);
        validConfirmation = resumedEntry != null;
      } else {
        validConfirmation = presentedConfirmation.consumeIfAuthorizes(
          executionId: runId,
          planSignature: planSignature,
          stepIndex: presentedConfirmation.stepIndex,
          stepId: ordered[presentedConfirmation.stepIndex].id,
          actionSignature: presentedConfirmation.actionSignature,
        );
      }
    }
    if (presentedConfirmation != null && !validConfirmation) {
      return (
        earlyAbort: const [
          TaskStepResult(
            status: TaskStepStatus.denied,
            reason:
                'confirmación inválida, expirada, consumida o no pendiente en el journal',
            failureKind: TaskFailureKind.terminal,
          ),
        ],
        state: null,
      );
    }
    if (resumedEntry != null) {
      activeRun.restoreEvidence(resumedEntry.evidenceByStep);
    }
    return (
      earlyAbort: null,
      state: _RunBootstrapState(
        startIndex: validConfirmation ? presentedConfirmation!.stepIndex : 0,
        validConfirmation: validConfirmation,
        resumedEntry: resumedEntry,
      ),
    );
  }

  /// Al reanudar no se repiten acciones físicas previas: solo se reconstruyen
  /// los valores de pasos observacionales/puros requeridos por el paso confirmado.
  Future<bool> _rebuildPriorObservationalSteps({
    required List<TaskStep> ordered,
    required int startIndex,
    required AutomationRun activeRun,
    required Map<TaskValueId, TaskValue> values,
    required AutomationConversationSnapshot conversation,
    required List<TaskStepResult> results,
  }) async {
    for (var index = 0; index < startIndex; index++) {
      final prior = ordered[index];
      final priorDefinition = semanticActionDefinition(prior.semanticAction)!;
      if (!priorDefinition.rebuildOnResume) continue;

      activeRun.enterStep(index);
      if (priorDefinition.risk != SemanticActionRisk.observation &&
          priorDefinition.risk != SemanticActionRisk.navigation) {
        activeRun.markPhysicalEffectDispatched();
      }
      final rebuiltContext = await _captureDecisionContext(
        run: activeRun,
        step: prior,
        values: values,
        conversation: conversation,
      );
      final rebuilt = await _runStep(
        prior,
        rebuiltContext,
        navigationHistory: activeRun.navigationHistory,
      );
      results.add(rebuilt);
      if (rebuilt.isFailure) return false;
      final rebuiltEvidence = rebuilt.evidence;
      if (rebuiltEvidence != null) {
        activeRun.recordEvidence(prior.id, rebuiltEvidence);
      }
      if (prior.produces != null && rebuilt.output != null) {
        values[prior.produces!] = rebuilt.output!;
      }
    }
    return true;
  }
}
