part of 'automation_coordinator.dart';

/// Orquestación de tareas multi-app mediante [TaskOrchestrator].
extension AutomationCoordinatorCrossApp on AutomationCoordinator {
  /// Ejecuta una tarea multi-app mediante [TaskOrchestrator].
  Future<List<TaskStepResult>?> runCrossAppTaskInternal(
    String goal, {
    AutomationRun? run,
    ActionConfirmation? confirmation,
    String? executionId,
    bool deterministicOnly = false,
  }) async {
    final orchestrator = _taskOrchestrator;
    if (orchestrator == null) return null;
    if (run != null &&
        (confirmation != null || executionId != null || run.goal != goal)) {
      return const [
        TaskStepResult(
          status: TaskStepStatus.failed,
          reason: 'ownership ambiguo o AutomationRun de otro objetivo',
        ),
      ];
    }
    final taskRun =
        run ??
        AutomationRun(
          executionId: executionId ?? confirmation?.executionId ?? _newId(),
          goal: goal,
          confirmation: confirmation,
        );
    final decomposer = deterministicOnly ? null : _taskDecomposer;
    final plan = decomposer != null
        ? await decomposer.decompose(goal)
        : _taskPlanner?.plan(goal);
    if (plan == null) return null;
    return orchestrator.run(plan, run: taskRun);
  }

  /// Ejecuta una tarea cross-app y consolida su [AutomationResult] y traza.
  Future<({AutomationResult result, List<TaskStepResult> steps})?>
  tryCrossAppInternal(
    String goal, {
    AutomationRun? run,
    ActionConfirmation? confirmation,
    String? executionId,
    bool deterministicOnly = true,
  }) async {
    if (run != null && (confirmation != null || executionId != null)) {
      throw StateError('AutomationRun no puede combinarse con estado legacy');
    }
    final taskRun =
        run ??
        AutomationRun(
          executionId: executionId ?? confirmation?.executionId ?? _newId(),
          goal: goal,
          confirmation: confirmation,
        );
    final steps = await runCrossAppTaskInternal(
      goal,
      run: taskRun,
      deterministicOnly: deterministicOnly,
    );
    if (steps == null) return null;
    final allCompleted =
        steps.isNotEmpty &&
        steps.every((s) => s.status == TaskStepStatus.completed);
    final anyFailed = steps.any((s) => s.status == TaskStepStatus.failed);
    final pendingStep = steps
        .where((s) => s.status == TaskStepStatus.needsConfirmation)
        .firstOrNull;
    final status = pendingStep != null
        ? AutomationResultStatus.paused
        : anyFailed
        ? AutomationResultStatus.failed
        : allCompleted
        ? AutomationResultStatus.completed
        : AutomationResultStatus.completedUnverified;
    final summary = steps
        .asMap()
        .entries
        .map((e) => 'step[${e.key}]:${e.value.status.name}')
        .join(', ');
    recordTrace(
      executionId: taskRun.executionId,
      goal: goal,
      status: status,
      summary: summary,
      startedAt: DateTime.now(),
    );
    return (
      result: AutomationResult(
        executionId: taskRun.executionId,
        status: status,
        reason: summary,
        confirmation: pendingStep?.confirmation,
      ),
      steps: steps,
    );
  }
}
