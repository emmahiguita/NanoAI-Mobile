part of 'automation_coordinator.dart';

/// Ejecución directa de planes, herramientas sueltas y comandos de usuario.
extension AutomationCoordinatorExecution on AutomationCoordinator {
  String _cancellationFeedback(AutomationRun run) =>
      run.hasDispatchedPhysicalEffect
      ? '[timeoutOutcomeUnknown] Ejecución cancelada tras iniciar efectos físicos; resultado incierto.'
      : '[cancelled] Ejecución cancelada por el usuario.';

  AutomationResultStatus _cancellationResultStatus(AutomationRun run) =>
      run.hasDispatchedPhysicalEffect
      ? AutomationResultStatus.outcomeUnknown
      : AutomationResultStatus.cancelled;

  String _cancellationStatusName(AutomationRun run) =>
      run.hasDispatchedPhysicalEffect ? 'outcomeUnknown' : 'cancelled';

  ToolOutcome _cancelledToolOutcome(AutomationRun run, String feedback) =>
      ToolOutcome(
        verdict: PolicyVerdict.denied,
        feedback: feedback,
        executionStatus: run.hasDispatchedPhysicalEffect
            ? ToolExecutionStatus.outcomeUnknown
            : ToolExecutionStatus.notExecuted,
      );

  Future<PlanOutcome> runPlanInternal(
    List<ToolCall> plan, {
    AutomationRun? run,
    ActionConfirmation? confirmation,
    String? executionId,
    bool confirmed = false,
    String? recordGoal,
    GoalExpectation? expectation,
    RuleExecutionAuthority? authority,
  }) async {
    if (run != null && (confirmation != null || executionId != null)) {
      throw StateError('AutomationRun no puede combinarse con estado legacy');
    }
    final planGoal = recordGoal ?? (plan.isEmpty ? '' : plan.first.tool);
    final planRun =
        run ??
        AutomationRun(
          executionId: executionId ?? confirmation?.executionId ?? _newId(),
          goal: planGoal,
          confirmation: confirmation,
        );
    final ownsRegistration = run == null;
    if (ownsRegistration && _activeRuns.containsKey(planRun.executionId)) {
      return const PlanOutcome(
        completed: false,
        steps: [
          ToolOutcome(
            verdict: PolicyVerdict.denied,
            feedback: '[runConflict] executionId ya está activo.',
          ),
        ],
        summary: '[runConflict] executionId ya está activo.',
      );
    }
    if (ownsRegistration) _activeRuns[planRun.executionId] = planRun;
    final startedAt = DateTime.now();
    try {
      planRun.beginPlanning();
      final outcome = await _dispatcher.runPlanGuarded(
        plan,
        confirmation: planRun.confirmation,
        executionId: planRun.executionId,
        confirmed: confirmed,
        cancellation: planRun.cancellation,
        onStep: planRun.enterStep,
        authority: authority,
        onPhysicalEffectDispatched: planRun.markPhysicalEffectDispatched,
      );
      if (outcome.confirmation != null) {
        planRun.waitForConfirmation(outcome.confirmation!);
      } else {
        planRun.beginVerification();
      }
      recordTrace(
        executionId: planRun.executionId,
        goal: planGoal,
        status: statusFromPlan(outcome),
        summary: outcome.summary,
        pauseIndex: outcome.pauseIndex,
        pauseTool: outcome.pauseCall?.tool,
        startedAt: startedAt,
      );
      if (ownsRegistration) {
        planRun.finish(
          status: statusFromPlan(outcome).name,
          reason: outcome.summary,
        );
      }
      return outcome;
    } on ExecutionCancelled {
      if (!ownsRegistration) rethrow;
      final feedback = _cancellationFeedback(planRun);
      final outcome = PlanOutcome(
        completed: false,
        steps: [_cancelledToolOutcome(planRun, feedback)],
        summary: feedback,
      );
      recordTrace(
        executionId: planRun.executionId,
        goal: planGoal,
        status: _cancellationResultStatus(planRun),
        summary: feedback,
        startedAt: startedAt,
      );
      planRun.finish(
        status: _cancellationStatusName(planRun),
        reason: feedback,
      );
      return outcome;
    } on Object catch (e, st) {
      if (!ownsRegistration) rethrow;
      debugPrint('[coordinator.runPlan] excepción no manejada: $e\n$st');
      final feedback = '[exception] Error inesperado en runPlan: $e';
      final outcome = PlanOutcome(
        completed: false,
        steps: [ToolOutcome(verdict: PolicyVerdict.denied, feedback: feedback)],
        summary: feedback,
      );
      recordTrace(
        executionId: planRun.executionId,
        goal: planGoal,
        status: AutomationResultStatus.failed,
        summary: feedback,
        startedAt: startedAt,
      );
      planRun.finish(status: 'failed', reason: feedback);
      return outcome;
    } finally {
      if (ownsRegistration &&
          identical(_activeRuns[planRun.executionId], planRun)) {
        _activeRuns.remove(planRun.executionId);
      }
    }
  }
}
