part of 'automation_coordinator.dart';

/// Ejecución directa de herramientas individuales y comandos en texto libre.
extension AutomationCoordinatorToolRuns on AutomationCoordinator {
  /// Ejecuta una única [ToolCall] con aislamiento en `_activeRuns` y traza.
  Future<ToolOutcome> runToolInternal(
    ToolCall call, {
    bool confirmed = false,
    String? executionId,
  }) async {
    final run = AutomationRun(
      executionId: executionId ?? _newId(),
      goal: call.tool,
    );
    if (_activeRuns.containsKey(run.executionId)) {
      return const ToolOutcome(
        verdict: PolicyVerdict.denied,
        feedback: '[runConflict] executionId ya está activo.',
      );
    }
    _activeRuns[run.executionId] = run;
    final startedAt = DateTime.now();
    try {
      run.beginPlanning();
      run.enterStep(0);
      final outcome = confirmed
          ? const ToolOutcome(
              verdict: PolicyVerdict.denied,
              feedback:
                  '[confirmationTokenRequired] La confirmación booleana no '
                  'autoriza una acción. Reanuda mediante ActionConfirmation.',
              executionStatus: ToolExecutionStatus.notExecuted,
            )
          : await _dispatcher.runToolGuarded(
              call,
              executionId: run.executionId,
              cancellation: run.cancellation,
              onPhysicalEffectDispatched: run.markPhysicalEffectDispatched,
            );
      if (!outcome.needsConfirmation) run.beginVerification();
      recordTrace(
        executionId: run.executionId,
        goal: call.tool,
        status: statusFromTool(outcome),
        summary: outcome.feedback,
        startedAt: startedAt,
      );
      run.finish(
        status: statusFromTool(outcome).name,
        reason: outcome.feedback,
      );
      return outcome;
    } on ExecutionCancelled {
      final feedback = _cancellationFeedback(run);
      final outcome = _cancelledToolOutcome(run, feedback);
      recordTrace(
        executionId: run.executionId,
        goal: call.tool,
        status: _cancellationResultStatus(run),
        summary: feedback,
        startedAt: startedAt,
      );
      run.finish(status: _cancellationStatusName(run), reason: feedback);
      return outcome;
    } on Object catch (e, st) {
      debugPrint('[coordinator.runTool] excepción no manejada: $e\n$st');
      final outcome = ToolOutcome(
        verdict: PolicyVerdict.denied,
        feedback: '[exception] Error inesperado en runTool: $e',
      );
      recordTrace(
        executionId: run.executionId,
        goal: call.tool,
        status: AutomationResultStatus.failed,
        summary: outcome.feedback,
        startedAt: startedAt,
      );
      run.finish(status: 'failed', reason: outcome.feedback);
      return outcome;
    } finally {
      if (identical(_activeRuns[run.executionId], run)) {
        _activeRuns.remove(run.executionId);
      }
    }
  }

  /// Ejecuta un comando textual directo manteniendo cancelación vía `_activeRuns`.
  Future<String> runCommandInternal(
    String command, {
    String? executionId,
  }) async {
    final run = AutomationRun(
      executionId: executionId ?? _newId(),
      goal: command,
    );
    _activeRuns[run.executionId] = run;
    try {
      run.beginPlanning();
      run.enterStep(0);
      final feedback = await _dispatcher.runCommand(
        command,
        executionId: run.executionId,
        cancellation: run.cancellation,
      );
      if (run.cancellation.isCancelled) {
        final cancelled = _cancellationFeedback(run);
        run.finish(status: _cancellationStatusName(run), reason: cancelled);
        return cancelled;
      }
      run.beginVerification();
      run.finish(status: 'returned', reason: feedback);
      return feedback;
    } on ExecutionCancelled {
      final cancelled = _cancellationFeedback(run);
      run.finish(status: _cancellationStatusName(run), reason: cancelled);
      return cancelled;
    } finally {
      if (identical(_activeRuns[run.executionId], run)) {
        _activeRuns.remove(run.executionId);
      }
    }
  }
}
