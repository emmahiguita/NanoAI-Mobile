part of 'task_orchestrator.dart';

/// Verificación de envío de búsqueda y selección semántica de resultados.
extension _TaskOrchestratorSearchSelect on TaskOrchestrator {
  /// Reobserva la pantalla con presupuesto corto para verificar transición tras
  /// enviar una búsqueda (sin repetir el submit ni asumir éxito sin evidencia).
  Future<TaskStepResult> _verifySearchSubmission({
    required String? beforeText,
    required int? beforeResults,
    required String acceptedReason,
  }) async {
    final readText = _readVisibleText;
    final detect = _detectSearchResults;
    if (readText == null && detect == null) {
      return TaskStepResult(
        status: TaskStepStatus.completedUnverified,
        reason: '$acceptedReason; sin fuente de verificación posterior',
      );
    }

    const waits = <Duration>[
      Duration.zero,
      Duration(milliseconds: 120),
      Duration(milliseconds: 240),
      Duration(milliseconds: 480),
    ];
    var partialEvidence = false;
    for (final wait in waits) {
      if (wait != Duration.zero) await Future<void>.delayed(wait);
      final afterText = readText != null ? await readText() : null;
      final afterResults = detect != null ? await detect() : null;
      final changed =
          beforeText != null && afterText != null && beforeText != afterText;
      final hasResults = afterResults != null && afterResults > 0;
      final resultSetChanged =
          beforeResults != null &&
          afterResults != null &&
          beforeResults != afterResults;

      if (changed && (hasResults || resultSetChanged)) {
        return TaskStepResult(
          status: TaskStepStatus.completed,
          reason:
              'búsqueda verificada: cambió la superficie y se observaron '
              '$afterResults resultado(s)',
        );
      }
      partialEvidence = partialEvidence || changed || resultSetChanged;
    }

    return TaskStepResult(
      status: TaskStepStatus.completedUnverified,
      reason: partialEvidence
          ? '$acceptedReason; transición observada sin resultados suficientes'
          : '$acceptedReason; sin cambio detectable dentro del presupuesto',
    );
  }

  /// Selecciona un resultado observado (por ordinal o texto) y verifica apertura.
  Future<TaskStepResult> _selectResult(
    AutomationConversationSnapshot goal, {
    required String executionId,
    String? confirmedActionSignature,
  }) async {
    final resolve = _resolveResult;
    final tap = _tap;
    if (resolve == null || tap == null) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin fuente de resolución/tap de resultados',
        failureKind: TaskFailureKind.terminal,
      );
    }

    final ResultTarget target = goal.resultOrdinal != null
        ? ResultOrdinal(goal.resultOrdinal!)
        : goal.resultText.isNotEmpty
        ? ResultText(goal.resultText)
        : const ResultOrdinal(1);

    final resolution = await resolve(target);
    if (resolution == null) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin snapshot de pantalla para resolver resultados',
        failureKind: TaskFailureKind.terminal,
      );
    }
    if (resolution is ResultNotFound) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'resultado no encontrado en pantalla',
        failureKind: TaskFailureKind.terminal,
      );
    }
    if (resolution is ResultIncompleteEvidence) {
      return TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason:
            'snapshot incompleto: ${resolution.observed.length} resultado(s) '
            'observados no prueban una selección única',
        failureKind: TaskFailureKind.terminal,
      );
    }
    if (resolution is ResultAmbiguous) {
      return TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason:
            'resultado ambiguo entre ${resolution.candidates.length} coincidencias (clarificación)',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final candidate = (resolution as ResultResolved).candidate;
    final readText = _readVisibleText;
    final before = readText != null ? await readText() : null;

    final selected = await tap(
      candidate.selector,
      confirmedActionSignature: confirmedActionSignature,
      semanticAction: 'selectResult',
      executionId: executionId,
    );
    if (!selected.completed) {
      return _stepFromAction(
        selected,
        completedReason: 'resultado seleccionado',
        recoverable: true,
      );
    }

    final after = readText != null ? await readText() : null;
    final changed = before != null && after != null && before != after;
    final title = candidate.title.toLowerCase();
    final contentObserved =
        after != null &&
        title.isNotEmpty &&
        after.toLowerCase().contains(title);

    if (changed && contentObserved) {
      await _skipAdIfPresent();
      return const TaskStepResult(
        status: TaskStepStatus.completed,
        reason: 'resultado abierto: contenido objetivo observado',
      );
    }
    if (changed) {
      return const TaskStepResult(
        status: TaskStepStatus.completedUnverified,
        reason: 'pantalla cambió (evidencia parcial de apertura)',
      );
    }
    return const TaskStepResult(
      status: TaskStepStatus.completedUnverified,
      reason: 'tap aceptado; sin cambio detectable de pantalla',
    );
  }
}
