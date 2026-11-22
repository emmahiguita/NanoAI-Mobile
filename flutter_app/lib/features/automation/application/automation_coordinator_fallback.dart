part of 'automation_coordinator.dart';

/// Rutas de respaldo (Candidate-First, AppLaunch, CrossApp semántico, LLM)
/// y manejo de planes orientados a objetivos visuales.
///
/// Qué hace: resuelve un plan cuando las rutas deterministas rápidas no
/// aplicaron, y valida si un plan visual requiere navegación orientada a
/// objetivos (`TaskOrchestrator`).
/// Cómo funciona: respeta la jerarquía estricta de menor a mayor costo
/// (Candidate-First → AppLaunch → CrossApp semántico → LLM Planner) y evita
/// reintentos duplicados usando las banderas de `_CoordinatorMetrics`.
/// Por qué existe: mantiene `_CoordinatorExecute` debajo de 200 líneas y
/// separa la lógica de fallback del ciclo principal `execute()`.
extension _CoordinatorFallback on AutomationCoordinator {
  Future<({List<ToolCall>? plan, AutomationResult? terminal})>
      _resolveFallbackPlan(
    String executionId,
    AutomationGoal goal,
    AutomationRun run,
    _CoordinatorMetrics m,
  ) async {
    final cf = _candidateFirst;
    if (cf != null) {
      final swC = Stopwatch()..start();
      final cp = await cf.plan(goal.text);
      swC.stop();
      m.candidateLatency = swC.elapsed;
      if (cp is CandidatePlanResolved) {
        m.runExpectation = cp.expectation;
        m.selectionMode = cp.selectionMode.name;
        m.koogInvoked = cp.koogInvoked;
        m.candidateCount = cp.candidateCount;
        return (plan: [cp.call], terminal: null);
      }
      if (cp is CandidatePlanGoverned) {
        return (plan: null, terminal: _resultFromGoverned(executionId, cp.outcome));
      }
      if (cp is CandidatePlanNoCandidate) {
        m.candidateCount = cp.candidateCount;
        m.legacyFallback = true;
        m.selectionMode = 'legacyFallback';
      }
    }

    final launch = _appLaunch == null ? null : await _appLaunch.resolve(goal.text);
    if (launch != null) {
      m.runExpectation = launch.expectation;
      return (plan: [launch.call], terminal: null);
    }

    m.semanticFallbackAttempted = true;
    final sem = await tryCrossApp(goal.text, run: run, deterministicOnly: false);
    if (sem != null) {
      m.taskStepsCount = sem.steps.length;
      m.zeroLlmTask = false;
      return (plan: null, terminal: sem.result);
    }

    final planner = _planner;
    if (planner == null) {
      return (
        plan: null,
        terminal: AutomationResult(
          executionId: executionId,
          status: AutomationResultStatus.noPlan,
          reason: 'Sin flujo verificado en cache ni plan provisto.',
        ),
      );
    }
    run.cancellation.throwIfCancelled();
    final planned = await planner.plan(goal.text);
    run.cancellation.throwIfCancelled();
    m.llmLatency = planned.llmLatency;
    m.generatedCount = planned.generated;
    m.rejectedCount = planned.rejected;
    if (planned.calls.isEmpty) {
      return (
        plan: null,
        terminal: AutomationResult(
          executionId: executionId,
          status: AutomationResultStatus.noPlan,
          reason: planned.unavailableReason ??
              'El planner LLM no produjo acciones verificables para el objetivo.',
        ),
      );
    }
    return (plan: planned.calls, terminal: null);
  }

  Future<AutomationResult> _handleGoalDirected(
    String executionId,
    AutomationGoal goal,
    AutomationRun run,
    _CoordinatorMetrics m,
  ) async {
    if (!m.deterministicCrossAppAttempted) {
      final det = await tryCrossApp(goal.text, run: run);
      if (det != null) {
        m.taskStepsCount = det.steps.length;
        m.zeroLlmTask = true;
        return det.result;
      }
    }
    if (!m.semanticFallbackAttempted) {
      final gd = await tryCrossApp(goal.text, run: run, deterministicOnly: false);
      if (gd != null) {
        m.taskStepsCount = gd.steps.length;
        m.zeroLlmTask = false;
        return gd.result;
      }
    }
    return AutomationResult(
      executionId: executionId,
      status: AutomationResultStatus.noPlan,
      reason: 'El plan visual requiere navegación orientada a objetivos, pero no produjo un TaskPlan semántico verificable.',
    );
  }
}
