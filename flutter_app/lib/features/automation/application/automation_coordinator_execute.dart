part of 'automation_coordinator.dart';

/// Flujo principal `execute()` y fallbacks finales de [AutomationCoordinator].
///
/// Qué hace: orquesta la secuencia de planeación -> ejecución gobernada ->
/// verificación -> aprendizaje SOUND -> trazabilidad, manejando cancelación y
/// excepciones sin dejar runs huérfanos en `_activeRuns`.
/// Cómo funciona: consulta estrategias deterministas/Candidate-First/AppLaunch
/// antes de invocar descomposición semántica o LLM local, y marca
/// `deterministicCrossAppAttempted` para evitar llamadas duplicadas.
/// Por qué existe: separa el flujo de control de `execute()` de la definición
/// de dependencias del coordinador.
extension _CoordinatorExecute on AutomationCoordinator {
  Future<AutomationResult> _executeInternal(
    AutomationGoal goal, {
    List<ToolCall>? plan,
    AutomationOptions? options,
  }) async {
    final startedAt = DateTime.now();
    final confirmed = options?.confirmed ?? false;
    final confirmation = options?.confirmation;
    final executionId =
        options?.executionId ?? confirmation?.executionId ?? _newId();
    if (_activeRuns.containsKey(executionId)) {
      return AutomationResult(
        executionId: executionId,
        status: AutomationResultStatus.denied,
        reason: 'Ya existe una ejecución activa con este executionId.',
      );
    }
    final run = AutomationRun(
      executionId: executionId,
      goal: goal.text,
      confirmation: confirmation,
      cancellation: ExecutionCancellationToken(isCurrent: options?.isCurrent),
    );
    _activeRuns[executionId] = run;
    final m = _CoordinatorMetrics(
      goalText: goal.text,
      runExpectation: goal.expectation,
    );

    AutomationResult finish(AutomationResult result) {
      m.emit(_c14Sink, result);
      run.finish(status: result.status.name, reason: result.reason);
      recordTrace(
        executionId: executionId,
        goal: goal.text,
        status: result.status,
        summary: result.reason,
        pauseIndex: result.pauseIndex,
        pauseTool: result.pauseTool,
        startedAt: startedAt,
      );
      return result;
    }

    try {
      run.beginPlanning();
      run.cancellation.throwIfCancelled();
      if (!InstructionTrust(userInstruction: goal.text).authorizesExecution()) {
        return finish(AutomationResult(
          executionId: executionId,
          status: AutomationResultStatus.noPlan,
          reason: 'Sin instrucción autorizada del usuario.',
        ));
      }

      if (plan == null) {
        final replyRes = _resolveReplyCapability(executionId, options);
        if (replyRes.terminal != null) return finish(replyRes.terminal!);
        plan = replyRes.plan;
      }
      plan ??= _resolveCatalogPlan(goal, m);

      if (plan == null) {
        final rc = await _resolveReplyCandidateFirst(executionId, goal, options, m);
        if (rc.terminal != null) return finish(rc.terminal!);
        plan = rc.plan;
      }

      if (plan == null) {
        final webSearch = _webSearchResolver?.resolve(goal.text);
        if (webSearch != null) {
          plan = [webSearch.call];
          m.runExpectation = webSearch.expectation;
          m.outputProvesGoal = webSearch.inApp;
        }
      }

      if (plan == null) {
        m.deterministicCrossAppAttempted = true;
        final crossApp = await tryCrossApp(goal.text, run: run);
        if (crossApp != null) {
          m.taskStepsCount = crossApp.steps.length;
          m.zeroLlmTask = true;
          return finish(crossApp.result);
        }
        final det = await tryDeterministic(goal.text, expectation: goal.expectation, run: run);
        if (det != null) {
          m.cacheHit = true;
          m.steps = det.steps.length;
          return finish(resultFromFlow(executionId, det.result));
        }
      }

      if (plan == null) {
        final fallback = await _resolveFallbackPlan(executionId, goal, run, m);
        if (fallback.terminal != null) return finish(fallback.terminal!);
        plan = fallback.plan!;
      }

      if (_dispatcher.requiresGoalDirectedExecution(plan)) {
        return finish(await _handleGoalDirected(executionId, goal, run, m));
      }

      run.cancellation.throwIfCancelled();
      plan = await resolveSelectors(plan, goal.text);
      run.cancellation.throwIfCancelled();

      m.steps = plan.length;
      final t = Stopwatch()..start();
      final outcome = await runPlan(
        plan,
        run: run,
        confirmed: confirmed,
        recordGoal: goal.text,
        expectation: m.runExpectation,
        authority: options?.authority,
      );
      t.stop();
      m.toolLatency = t.elapsed;
      final base = resultFromPlan(executionId, outcome);
      final r = await finalizeExecution(
        executionId: executionId,
        goal: goal.text,
        base: base,
        expectation: m.runExpectation,
        outputProvesGoal: m.outputProvesGoal,
      );
      await learn(goal.text, plan, r, m.runExpectation);
      recordMemory(goal.text, plan, r.status);
      return finish(r);
    } on ExecutionCancelled {
      final started = run.hasDispatchedPhysicalEffect;
      return finish(AutomationResult(
        executionId: executionId,
        status: started ? AutomationResultStatus.outcomeUnknown : AutomationResultStatus.cancelled,
        reason: started
            ? 'Ejecución cancelada tras iniciar efectos físicos; resultado incierto.'
            : 'Ejecución cancelada por el usuario.',
      ));
    } on Object catch (e, st) {
      debugPrint('[coordinator.execute] excepción no manejada: $e\n$st');
      final started = run.hasDispatchedPhysicalEffect;
      return finish(AutomationResult(
        executionId: executionId,
        status: started ? AutomationResultStatus.outcomeUnknown : AutomationResultStatus.failed,
        reason: '[coordinatorException] $e',
      ));
    } finally {
      if (identical(_activeRuns[executionId], run)) _activeRuns.remove(executionId);
    }
  }
}
