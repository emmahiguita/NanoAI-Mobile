part of 'automation_coordinator.dart';

/// Operaciones públicas delegadas de [AutomationCoordinator].
///
/// Qué hace: expone `withSink`, `tryDeterministic`, `tryKnownFlow`,
/// `runCrossAppTask`, `tryCrossApp`, `runPlan`, `runTool` y `runCommand`.
/// Cómo funciona: extiende [AutomationCoordinator] dentro de la misma
/// biblioteca, preservando la API pública exacta sin inflar el archivo raíz.
/// Por qué existe: mantiene `automation_coordinator.dart` debajo de 200 líneas.
extension AutomationCoordinatorOps on AutomationCoordinator {
  AutomationCoordinator withSink(void Function(C14Execution) sink) =>
      AutomationCoordinator(
        dispatcher: _dispatcher,
        mode: _mode,
        cache: _cache,
        flowExecutor: _flowExecutor,
        ledger: _ledger,
        planner: _planner,
        verifyGoal: _verifyGoal,
        catalog: _catalog,
        objectMemory: _objectMemory,
        perceptionMux: _perceptionMux,
        appLaunch: _appLaunch,
        webSearchResolver: _webSearchResolver,
        candidateFirst: _candidateFirst,
        taskPlanner: _taskPlanner,
        taskOrchestrator: _taskOrchestrator,
        taskDecomposer: _taskDecomposer,
        onMemoryUpdate: _onMemoryUpdate,
        c14Sink: sink,
      );

  Future<({FlowExecutionResult result, List<ToolCall> steps})?> tryDeterministic(
    String goal, {
    GoalExpectation? expectation,
    AutomationRun? run,
    ActionConfirmation? confirmation,
  }) =>
      tryDeterministicInternal(
        goal,
        expectation: expectation,
        run: run,
        confirmation: confirmation,
      );

  Future<({AutomationResult result, List<ToolCall> steps})?> tryKnownFlow(
    String goal,
  ) =>
      tryKnownFlowInternal(goal);

  Future<List<TaskStepResult>?> runCrossAppTask(
    String goal, {
    AutomationRun? run,
    ActionConfirmation? confirmation,
    String? executionId,
    bool deterministicOnly = false,
  }) =>
      runCrossAppTaskInternal(
        goal,
        run: run,
        confirmation: confirmation,
        executionId: executionId,
        deterministicOnly: deterministicOnly,
      );

  Future<({AutomationResult result, List<TaskStepResult> steps})?> tryCrossApp(
    String goal, {
    AutomationRun? run,
    ActionConfirmation? confirmation,
    String? executionId,
    bool deterministicOnly = true,
  }) =>
      tryCrossAppInternal(
        goal,
        run: run,
        confirmation: confirmation,
        executionId: executionId,
        deterministicOnly: deterministicOnly,
      );

  Future<PlanOutcome> runPlan(
    List<ToolCall> plan, {
    AutomationRun? run,
    ActionConfirmation? confirmation,
    String? executionId,
    bool confirmed = false,
    String? recordGoal,
    GoalExpectation? expectation,
    RuleExecutionAuthority? authority,
  }) =>
      runPlanInternal(
        plan,
        run: run,
        confirmation: confirmation,
        executionId: executionId,
        confirmed: confirmed,
        recordGoal: recordGoal,
        expectation: expectation,
        authority: authority,
      );

  Future<ToolOutcome> runTool(
    ToolCall call, {
    bool confirmed = false,
    String? executionId,
  }) =>
      runToolInternal(call, confirmed: confirmed, executionId: executionId);

  Future<String> runCommand(String command, {String? executionId}) =>
      runCommandInternal(command, executionId: executionId);
}
