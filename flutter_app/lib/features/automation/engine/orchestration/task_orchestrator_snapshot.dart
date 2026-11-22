part of 'task_orchestrator.dart';

/// Captura de snapshot de notificaciones, situación estructural y memoria
/// para construir el [AutomationContext] de cada paso del plan.
extension _TaskOrchestratorSnapshot on TaskOrchestrator {
  Future<AutomationContext> _captureDecisionContext({
    required AutomationRun run,
    required TaskStep step,
    required Map<TaskValueId, TaskValue> values,
    required AutomationConversationSnapshot conversation,
    ExecutionJournalEntry? journalEntry,
  }) async {
    var notifications = const <NotificationObject>[];
    String? notificationFailure;
    final needsNotifications =
        step.semanticAction == 'readNotification' ||
        ((step.semanticAction == 'openApp' ||
                step.semanticAction == 'openConversation') &&
            conversation.appName.isEmpty &&
            conversation.target.isNotEmpty);
    if (needsNotifications) {
      try {
        notifications = [
          for (final map in (await _listNotifications()).whereType<Map>())
            NotificationObject.fromMap(map.cast<dynamic, dynamic>()),
        ];
      } on Object catch (error) {
        notificationFailure = 'no se pudieron leer notificaciones: $error';
      }
    }

    var perception = const AutomationPerceptionSnapshot.notRequired();
    final needsStructuralSituation =
        step.semanticAction == 'openConversation' ||
        step.semanticAction == 'activateElement' ||
        step.semanticAction == 'fillElement';
    if (needsStructuralSituation) {
      perception = await _observeStructuralSituation();
    }

    final memory = _memorySource?.call();
    final targetConcept = _pickTargetConcept(conversation);
    return AutomationContext(
      goal: run.goal,
      decisionStepId: step.id,
      execution: AutomationExecutionSnapshot.fromRun(
        run,
        journalEntry: journalEntry,
      ),
      world: AutomationWorldSnapshot(
        values,
        notifications: notifications,
        notificationFailure: notificationFailure,
      ),
      perception: perception,
      conversation: conversation,
      relevantMemory: memory == null
          ? null
          : RelevantAutomationMemory(
              objectMemory: memory,
              targetConcept: targetConcept,
              packageName: perception.situation?.packageName ?? '',
            ),
      evidence: run.evidenceSnapshot,
      capturedAt: DateTime.now().toUtc(),
    );
  }

  Future<AutomationPerceptionSnapshot> _observeStructuralSituation() async {
    final observe = _currentSituationSource;
    if (observe == null) {
      return const AutomationPerceptionSnapshot.unavailable(
        'sin fuente de situación actual para navegar',
      );
    }
    try {
      final situation = await observe();
      if (situation == null ||
          !situation.hasStructuralEvidence ||
          situation.packageName.isEmpty) {
        return const AutomationPerceptionSnapshot.unavailable(
          'situación actual ausente o sin evidencia estructural',
        );
      }
      return AutomationPerceptionSnapshot.observed(situation);
    } on Object catch (error) {
      return AutomationPerceptionSnapshot.unavailable(
        'no se pudo observar la situación actual: $error',
      );
    }
  }

  String _pickTargetConcept(AutomationConversationSnapshot conversation) {
    if (conversation.target.isNotEmpty) return conversation.target;
    if (conversation.query.isNotEmpty) return conversation.query;
    if (conversation.uiActionTarget.isNotEmpty) return conversation.uiActionTarget;
    if (conversation.uiTarget.isNotEmpty) return conversation.uiTarget;
    return conversation.appName;
  }

  String? _insufficientDependency(
    TaskStep step,
    Map<String, RequiredEvidence> evidenceByStep,
  ) {
    for (final dependency in step.dependencies) {
      final required = step.evidenceRequiredFrom(dependency);
      final actual = evidenceByStep[dependency];
      if (actual == null ||
          (required == RequiredEvidence.verified &&
              actual != RequiredEvidence.verified)) {
        return 'La dependencia "$dependency" no aporta evidencia '
            '${required.name}; se bloquea ${step.semanticAction}.';
      }
    }
    return null;
  }

  String _semanticActionSignature({
    required String planSignature,
    required TaskStep step,
    required String goal,
  }) => canonicalFingerprint({
    'plan': planSignature,
    'step': step.id,
    'action': step.semanticAction,
    'goal': goal,
  });

  ExecutionJournalStatus _journalStatus(TaskStepStatus status) =>
      switch (status) {
        TaskStepStatus.completed => ExecutionJournalStatus.verified,
        TaskStepStatus.completedUnverified =>
          ExecutionJournalStatus.completedUnverified,
        TaskStepStatus.needsConfirmation =>
          ExecutionJournalStatus.waitingConfirmation,
        TaskStepStatus.outcomeUnknown => ExecutionJournalStatus.outcomeUnknown,
        TaskStepStatus.denied => ExecutionJournalStatus.cancelled,
        TaskStepStatus.needsMoreEvidence ||
        TaskStepStatus.failed => ExecutionJournalStatus.failed,
      };

  Future<TaskStepResult> _closeStepJournal({
    required AutomationRun activeRun,
    required TaskStep step,
    required int stepIndex,
    required String runId,
    required String planSignature,
    required String goalFingerprint,
    required String semanticActionSignature,
    required bool irreversible,
    required TaskStepResult result,
  }) async {
    var closedResult = result;
    final finalEvidence = closedResult.evidence;
    if (finalEvidence != null) activeRun.recordEvidence(step.id, finalEvidence);
    if (closedResult.status != TaskStepStatus.needsConfirmation) {
      activeRun.beginVerification();
    }
    final finalEntry = ExecutionJournalEntry(
      runId: runId,
      planSignature: planSignature,
      goalFingerprint: goalFingerprint,
      currentStep: stepIndex,
      stepId: step.id,
      status: _journalStatus(closedResult.status),
      irreversible: irreversible,
      actionSignature: semanticActionSignature,
      verificationState: closedResult.reason,
      timestamp: DateTime.now().toUtc(),
      pendingConfirmation: closedResult.confirmation,
      evidenceByStep: activeRun.evidenceSnapshot,
      semanticAction: step.semanticAction,
    );
    try {
      await _journal?.save(finalEntry);
    } on Object catch (error) {
      if (!irreversible) rethrow;
      closedResult = TaskStepResult(
        status: TaskStepStatus.outcomeUnknown,
        reason:
            'la acción pudo ejecutarse, pero no se pudo cerrar el journal ($error); no debe repetirse',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final verifiedHook = _onVerifiedStep;
    if (verifiedHook != null &&
        finalEntry.status == ExecutionJournalStatus.verified) {
      try {
        verifiedHook(finalEntry);
      } on Object {
        // Best-effort: la recolección de skills jamás falla la tarea.
      }
    }
    return closedResult;
  }
}
