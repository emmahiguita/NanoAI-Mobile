part of 'automation_coordinator.dart';

/// Ejecución de flujos deterministas, tareas cross-app y resolución semántica.
extension AutomationCoordinatorFlows on AutomationCoordinator {
  /// Intenta resolver [goal] con un flujo VERIFICADO en cache (sin LLM).
  Future<({FlowExecutionResult result, List<ToolCall> steps})?>
  tryDeterministicInternal(
    String goal, {
    GoalExpectation? expectation,
    AutomationRun? run,
    ActionConfirmation? confirmation,
  }) async {
    final startedAt = DateTime.now();
    final cache = _cache;
    final flow = _flowExecutor;
    if (cache == null || flow == null) return null;
    final verified = cache.planFor(goal);
    if (verified == null) return null;
    // La memoria nunca puede degradar el invariante de navegación.
    if (_dispatcher.requiresGoalDirectedExecution(verified.steps)) {
      cache.recordFailure(goal);
      return null;
    }
    if (run != null && confirmation != null) {
      throw StateError(
        'AutomationRun no puede combinarse con confirmación legacy',
      );
    }
    final flowRun =
        run ??
        AutomationRun(
          executionId: confirmation?.executionId ?? _newId(),
          goal: goal,
          confirmation: confirmation,
        );
    flowRun.beginPlanning();
    final result = await flow.execute(
      NanoFlow(goal: goal, steps: verified.steps, goalExpectation: expectation),
      confirmation: flowRun.confirmation,
      executionId: flowRun.executionId,
      cancellation: flowRun.cancellation,
      onStep: flowRun.enterStep,
      onPhysicalEffectDispatched: flowRun.markPhysicalEffectDispatched,
    );
    if (result.plan.confirmation != null) {
      flowRun.waitForConfirmation(result.plan.confirmation!);
    } else {
      flowRun.beginVerification();
    }
    if (!result.completed && result.plan.pauseIndex == null) {
      cache.recordFailure(goal);
    }
    recordTrace(
      executionId: flowRun.executionId,
      goal: goal,
      status: statusFromFlow(result),
      summary: result.plan.summary,
      pauseIndex: result.plan.pauseIndex,
      pauseTool: result.plan.pauseCall?.tool,
      startedAt: startedAt,
    );
    if (run == null) {
      flowRun.finish(
        status: statusFromFlow(result).name,
        reason: result.plan.summary,
      );
    }
    return (result: result, steps: verified.steps);
  }

  /// Ejecuta exclusivamente un flujo conocido del catálogo, sin planner.
  Future<({AutomationResult result, List<ToolCall> steps})?>
  tryKnownFlowInternal(String goal) async {
    final known = _catalog?.forGoal(goal);
    if (known == null || known.steps.isEmpty) return null;
    final result = await execute(
      AutomationGoal(text: goal, expectation: known.expectation),
    );
    return (result: result, steps: known.steps);
  }

  /// Actualiza la caché de experiencia tras completar un objetivo verificado.
  Future<void> learn(
    String goal,
    List<ToolCall> plan,
    AutomationResult result,
    GoalExpectation? expectation,
  ) async {
    final cache = _cache;
    if (cache == null || expectation == null) return;
    if (result.status == AutomationResultStatus.completed) {
      cache.recordSuccess(goal, plan);
    } else {
      cache.recordFailure(goal);
    }
  }

  /// Resuelve selectores semánticos mediante [PerceptionMux] cuando existe.
  Future<List<ToolCall>> resolveSelectors(
    List<ToolCall> plan,
    String goal,
  ) async {
    final mux = _perceptionMux;
    final resolved = <ToolCall>[];
    for (final c in plan) {
      final sel = c.selector ?? '';
      final concept = conceptFromSelector(sel);
      final semantic =
          sel.startsWith('text=') ||
          sel.startsWith('text~=') ||
          sel.startsWith('desc=') ||
          sel.startsWith('desc~=');
      if (semantic && concept.isNotEmpty) {
        var used = sel;
        if (mux != null) {
          final perceived = await mux.resolve(concept);
          if (perceived != null) used = perceived;
        }
        resolved.add(ToolCall(tool: c.tool, selector: used, text: c.text));
      } else {
        resolved.add(c);
      }
    }
    return resolved;
  }
}
