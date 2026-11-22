part of 'task_orchestrator.dart';

/// Acciones de búsqueda dentro de una aplicación: apertura del campo de
/// búsqueda (con recuperación atrás acotada), escritura de query y submit IME/UI.
extension _TaskOrchestratorSearchWrite on TaskOrchestrator {
  Future<TaskStepResult> _writeQuery(
    AutomationConversationSnapshot goal, {
    required String executionId,
    String? confirmedActionSignature,
  }) async {
    if (goal.query.isEmpty) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin query de búsqueda',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final resolveInput = _resolveInputSurfaceFor;
    final write = _writeText;
    if (resolveInput == null || write == null) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin fuente de escritura/observación',
        failureKind: TaskFailureKind.terminal,
      );
    }

    var input = await resolveInput('search');
    if (input == null || input.isEmpty) {
      final opened = await _openSearchInput(
        goal: goal,
        resolveInput: resolveInput,
        executionId: executionId,
        confirmedActionSignature: confirmedActionSignature,
      );
      if (opened.failure != null) return opened.failure!;
      input = opened.input!;
    }

    final action = await write(
      input,
      goal.query,
      confirmedActionSignature: confirmedActionSignature,
      semanticAction: 'writeQuery',
    );
    return _stepFromAction(
      action,
      completedReason: 'query escrita en el campo de búsqueda',
      recoverable: true,
    );
  }

  Future<({String? input, TaskStepResult? failure})> _openSearchInput({
    required AutomationConversationSnapshot goal,
    required Future<String?> Function(String kind) resolveInput,
    required String executionId,
    required String? confirmedActionSignature,
  }) async {
    final resolveAction = _resolveActionSurface;
    final tap = _tap;
    if (resolveAction == null || tap == null) {
      return (
        input: null,
        failure: const TaskStepResult(
          status: TaskStepStatus.failed,
          reason: 'sin campo de búsqueda ni fuente para abrirlo',
          failureKind: TaskFailureKind.recoverable,
        ),
      );
    }
    final icon = await resolveAction('search');
    if (icon == null || icon.isEmpty) {
      return (
        input: null,
        failure: await _recoverMissingSearchIcon(goal, resolveAction, tap),
      );
    }
    final openSearch = await tap(
      icon,
      confirmedActionSignature: confirmedActionSignature,
      semanticAction: 'writeQuery',
      executionId: executionId,
    );
    if (!openSearch.completed) {
      return (
        input: null,
        failure: _stepFromAction(
          openSearch,
          completedReason: 'búsqueda abierta',
          recoverable: true,
        ),
      );
    }
    final input = await _resolveInputWithSettle(resolveInput, icon);
    if (input == null || input.isEmpty) {
      return (
        input: null,
        failure: const TaskStepResult(
          status: TaskStepStatus.failed,
          reason: 'el icono de búsqueda no abrió un campo editable',
          failureKind: TaskFailureKind.recoverable,
        ),
      );
    }
    return (input: input, failure: null);
  }

  Future<TaskStepResult> _submitSearch(
    AutomationConversationSnapshot goal, {
    required String executionId,
    String? confirmedActionSignature,
  }) async {
    final readText = _readVisibleText;
    final detect = _detectSearchResults;
    final before = readText != null ? await readText() : null;
    final beforeResults = detect != null ? await detect() : null;
    final resolveAction = _resolveActionSurface;
    final tap = _tap;
    final action = resolveAction == null ? null : await resolveAction('search');
    if (action == null || action.isEmpty) {
      final submitInput = _submitInput;
      if (submitInput == null) {
        return const TaskStepResult(
          status: TaskStepStatus.completedUnverified,
          reason: 'query escrita; sin botón ni adaptador IME para submit',
        );
      }
      final expectedPackage = goal.appName.isEmpty
          ? ''
          : await _resolveAppPackage?.call(goal.appName) ?? '';
      final submitted = await submitInput(expectedPackageName: expectedPackage);
      if (!submitted.completed) {
        return _stepFromAction(
          submitted,
          completedReason: 'búsqueda enviada mediante el editor',
          recoverable: true,
        );
      }
      return _verifySearchSubmission(
        beforeText: before,
        beforeResults: beforeResults,
        acceptedReason: submitted.reason,
      );
    }
    if (tap == null) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'botón de búsqueda observado, pero no hay ejecutor de toque',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final submitted = await tap(
      action,
      confirmedActionSignature: confirmedActionSignature,
      semanticAction: 'submitSearch',
      executionId: executionId,
    );
    if (!submitted.completed) {
      return _stepFromAction(
        submitted,
        completedReason: 'búsqueda enviada',
        recoverable: true,
      );
    }
    return _verifySearchSubmission(
      beforeText: before,
      beforeResults: beforeResults,
      acceptedReason: 'botón de búsqueda aceptado',
    );
  }
}
