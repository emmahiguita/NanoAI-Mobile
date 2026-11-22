part of 'task_orchestrator.dart';

/// Pasos de datos, archivos, URLs y comandos Linux de [TaskOrchestrator].
///
/// Qué hace: implementa `readNotification`, `extractUrl`, `writeFile`,
/// `openUrl` y `linux.*` (`list`, `readFile`, `writeFile`, `run`).
/// Cómo funciona: lee valores tipados (`TextValue`, `UrlValue`, `FilePathValue`)
/// desde `context.world.values` mediante `inputBindings` y delega efectos a
/// los adaptadores inyectados (`_writeFile`, `_openUrl`, `_linuxRun`).
/// Por qué existe: mantiene `task_orchestrator_steps.dart` debajo de 200 líneas
/// aplicando SRP.
extension _TaskOrchestratorDataSteps on TaskOrchestrator {
  TaskStepResult _readNotification(AutomationContext context) {
    final failure = context.world.notificationFailure;
    if (failure != null) {
      return TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: failure,
        failureKind: TaskFailureKind.terminal,
      );
    }
    final notifications = context.world.notifications;
    if (notifications.isEmpty) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin notificaciones activas',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final first = notifications.first;
    final text = first.messageText.isNotEmpty ? first.messageText : first.text;
    return TaskStepResult(
      status: TaskStepStatus.completed,
      reason: 'notificación más reciente leída',
      output: TextValue(text),
    );
  }

  TaskStepResult _extractUrl(
    TaskStep step,
    Map<TaskValueId, TaskValue> values,
  ) {
    final binding = step.inputBindings['text'];
    final source = binding == null ? null : values[binding.source];
    if (source is! TextValue || source.text.isEmpty) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin texto fuente para extraer URL',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final url = const ObservedDataExtractor().extract(source.text).primary;
    if (url == null) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'no se encontró URL en el texto observado',
        failureKind: TaskFailureKind.terminal,
      );
    }
    return TaskStepResult(
      status: TaskStepStatus.completed,
      reason: 'URL extraída',
      output: UrlValue(url),
    );
  }

  Future<TaskStepResult> _writeFileStep(
    TaskStep step,
    Map<TaskValueId, TaskValue> values, {
    String? confirmedActionSignature,
  }) async {
    final binding = step.inputBindings['content'];
    final value = binding == null ? null : values[binding.source];
    if (value is! UrlValue) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin URL para escribir',
      );
    }
    const path = '/root/nano_observed_link.txt';
    final action = await _writeFile(
      path,
      value.url,
      confirmedActionSignature: confirmedActionSignature,
      semanticAction: 'writeFile',
    );
    return _stepFromAction(
      action,
      completedReason: 'URL escrita a archivo',
      output: const FilePathValue(path),
      recoverable: true,
    );
  }

  Future<TaskStepResult> _openUrlStep(
    TaskStep step,
    Map<TaskValueId, TaskValue> values, {
    String? confirmedActionSignature,
  }) async {
    final binding = step.inputBindings['url'];
    final value = binding == null ? null : values[binding.source];
    if (value is! UrlValue) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'sin URL para abrir',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final action = await _openUrl(
      value.url,
      confirmedActionSignature: confirmedActionSignature,
      semanticAction: 'openUrl',
    );
    return _stepFromAction(
      action,
      completedReason: 'URL abierta',
      recoverable: true,
    );
  }

  /// Ejecuta un step `linux.*` leyendo `command`/`path` y `content` de bindings.
  Future<TaskStepResult> _linuxStep(
    TaskStep step,
    Map<TaskValueId, TaskValue> values, {
    required String tool,
    String? confirmedActionSignature,
  }) async {
    final linuxRun = _linuxRun;
    if (linuxRun == null) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'linuxRun no inyectado en este orchestrator',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final commandBinding =
        step.inputBindings['command'] ?? step.inputBindings['path'];
    final commandValue =
        commandBinding == null ? null : values[commandBinding.source];
    final command = switch (commandValue) {
      TextValue(:final text) => text.trim(),
      FilePathValue(:final path) => path.trim(),
      _ => '',
    };
    if (command.isEmpty) {
      return const TaskStepResult(
        status: TaskStepStatus.needsMoreEvidence,
        reason: 'step linux sin binding command/path resuelto',
        failureKind: TaskFailureKind.terminal,
      );
    }
    final contentBinding = step.inputBindings['content'];
    final contentValue =
        contentBinding == null ? null : values[contentBinding.source];
    final content = contentValue is TextValue ? contentValue.text : null;
    final arguments = content != null ? [content] : const <String>[];
    final action = await linuxRun(
      command,
      arguments,
      confirmedActionSignature: confirmedActionSignature,
      semanticAction: tool,
    );
    return _stepFromAction(
      action,
      completedReason: '$tool completado',
      recoverable: tool == 'linux.run',
    );
  }
}
