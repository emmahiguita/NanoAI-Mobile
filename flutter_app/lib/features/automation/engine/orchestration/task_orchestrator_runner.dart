part of 'task_orchestrator.dart';

/// Bucle principal de ejecución topológica con journal durable, confirmación
/// diferida y recuperación acotada por paso.
extension _TaskOrchestratorRunner on TaskOrchestrator {
  Future<List<TaskStepResult>> _runOrchestratedPlan({
    required TaskPlan plan,
    required AutomationRun activeRun,
  }) async {
    activeRun.beginPlanning();
    final presentedConfirmation = activeRun.confirmation;
    final values = <TaskValueId, TaskValue>{};
    final results = <TaskStepResult>[];
    var replans = 0;
    final conversation = _parseGoal(plan.goal);
    final ordered = plan.ordered;
    final planSignature = _planSignature(plan, ordered);
    final runId = activeRun.executionId;
    final goalFingerprint = canonicalFingerprint(plan.goal);

    final prepared = await _prepareRun(
      plan: plan,
      ordered: ordered,
      planSignature: planSignature,
      goalFingerprint: goalFingerprint,
      activeRun: activeRun,
      presentedConfirmation: presentedConfirmation,
    );
    if (prepared.earlyAbort != null) return prepared.earlyAbort!;
    final bootstrap = prepared.state!;

    final rebuiltOk = await _rebuildPriorObservationalSteps(
      ordered: ordered,
      startIndex: bootstrap.startIndex,
      activeRun: activeRun,
      values: values,
      conversation: conversation,
      results: results,
    );
    if (!rebuiltOk) return results;

    for (var stepIndex = bootstrap.startIndex; stepIndex < ordered.length; stepIndex++) {
      final step = ordered[stepIndex];
      final cancelResult = _checkCancellationBeforeStep(activeRun);
      if (cancelResult != null) {
        results.add(cancelResult);
        break;
      }
      activeRun.enterStep(stepIndex);
      var decisionContext = await _captureDecisionContext(
        run: activeRun,
        step: step,
        values: values,
        conversation: conversation,
      );
      final gateFailure = _validateStepPreconditions(step, decisionContext.evidence);
      if (gateFailure != null) {
        results.add(gateFailure);
        break;
      }

      final definition = semanticActionDefinition(step.semanticAction)!;
      final semanticActionSignature = _semanticActionSignature(
        planSignature: planSignature,
        step: step,
        goal: plan.goal,
      );
      final plannedEntry = ExecutionJournalEntry(
        runId: runId,
        planSignature: planSignature,
        goalFingerprint: goalFingerprint,
        currentStep: stepIndex,
        stepId: step.id,
        status: ExecutionJournalStatus.planned,
        irreversible: definition.irreversible,
        actionSignature: semanticActionSignature,
        verificationState: 'plan validado; acción aún no iniciada',
        timestamp: DateTime.now().toUtc(),
        evidenceByStep: decisionContext.evidence,
        semanticAction: step.semanticAction,
      );

      final confirmedStep =
          bootstrap.validConfirmation && stepIndex == presentedConfirmation!.stepIndex;
      final intentOutcome = await _authorizeJournalIntent(
        definition: definition,
        plannedEntry: plannedEntry,
        confirmedStep: confirmedStep,
        resumedEntry: bootstrap.resumedEntry,
      );
      if (intentOutcome.denied != null) {
        results.add(intentOutcome.denied!);
        break;
      }

      final decisionJournal = intentOutcome.intent ?? plannedEntry;
      decisionContext = decisionContext.withExecution(
        AutomationExecutionSnapshot.fromRun(activeRun, journalEntry: decisionJournal),
        capturedAt: DateTime.now().toUtc(),
      );
      if (definition.risk != SemanticActionRisk.observation &&
          definition.risk != SemanticActionRisk.navigation) {
        activeRun.markPhysicalEffectDispatched();
      }

      final execOutcome = await _executeStepWithRetries(
        step: step,
        definition: definition,
        activeRun: activeRun,
        decisionContext: decisionContext,
        decisionJournal: decisionJournal,
        values: values,
        conversation: conversation,
        planSignature: planSignature,
        stepIndex: stepIndex,
        confirmedActionSignature:
            confirmedStep ? presentedConfirmation.actionSignature : null,
        executionIntent: intentOutcome.intent,
        replans: replans,
      );
      replans = execOutcome.replans;

      final closed = await _closeStepJournal(
        activeRun: activeRun,
        step: step,
        stepIndex: stepIndex,
        runId: runId,
        planSignature: planSignature,
        goalFingerprint: goalFingerprint,
        semanticActionSignature: semanticActionSignature,
        irreversible: definition.irreversible,
        result: execOutcome.result,
      );
      results.add(closed);
      if (closed.isFailure) break;
      if (step.produces != null && closed.output != null) {
        values[step.produces!] = closed.output!;
      }
    }
    return results;
  }

  TaskStepResult? _checkCancellationBeforeStep(AutomationRun activeRun) {
    try {
      activeRun.cancellation.throwIfCancelled();
      return null;
    } on ExecutionCancelled {
      return TaskStepResult(
        status: activeRun.hasDispatchedPhysicalEffect
            ? TaskStepStatus.needsMoreEvidence
            : TaskStepStatus.failed,
        reason: activeRun.hasDispatchedPhysicalEffect
            ? 'cancelado tras iniciar efectos físicos; resultado incierto'
            : 'cancelado por el usuario',
        failureKind: TaskFailureKind.terminal,
      );
    }
  }

  TaskStepResult? _validateStepPreconditions(
    TaskStep step,
    Map<String, RequiredEvidence> evidence,
  ) {
    final insufficient = _insufficientDependency(step, evidence);
    if (insufficient != null) {
      return TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: insufficient,
        failureKind: TaskFailureKind.terminal,
      );
    }
    final definition = semanticActionDefinition(step.semanticAction)!;
    if (definition.requiresContextLock && _commitGuard == null) {
      return TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: '${step.semanticAction} requiere ContextLock según la política semántica',
        failureKind: TaskFailureKind.terminal,
      );
    }
    return null;
  }
}
