part of 'task_orchestrator.dart';

/// Despachador de pasos semánticos para [TaskOrchestrator].
///
/// Qué hace: enruta cada `step.semanticAction` hacia su implementación en los
/// módulos especializados (`data_steps`, `open_conversation`, `actions`).
/// Cómo funciona: recibe el paso, el contexto de ejecución y las firmas de
/// confirmación, devolviendo un [TaskStepResult] tipado.
/// Por qué existe: actúa como tabla de despacho única y legible (< 200 líneas).
extension _TaskOrchestratorSteps on TaskOrchestrator {
  Future<TaskStepResult> _runStep(
    TaskStep step,
    AutomationContext context, {
    required NavigationHistory navigationHistory,
    String? confirmedActionSignature,
    ExecutionJournalEntry? executionIntent,
  }) async {
    final values = context.world.values;
    final goal = context.conversation;
    switch (step.semanticAction) {
      case 'readNotification':
        return _readNotification(context);
      case 'extractUrl':
        return _extractUrl(step, values);
      case 'writeFile':
        return _writeFileStep(
          step,
          values,
          confirmedActionSignature: confirmedActionSignature,
        );
      case 'openUrl':
        return _openUrlStep(
          step,
          values,
          confirmedActionSignature: confirmedActionSignature,
        );
      case 'openApp':
        return _openApp(
          context,
          goal,
          confirmedActionSignature: confirmedActionSignature,
        );
      case 'openConversation':
        return _openConversation(
          context,
          goal,
          navigationHistory: navigationHistory,
          executionId: context.execution.executionId,
          confirmedActionSignature: confirmedActionSignature,
        );
      case 'activateElement':
        return _activateElement(
          context,
          goal,
          executionIntent: executionIntent,
          confirmedActionSignature: confirmedActionSignature,
        );
      case 'fillElement':
        return _fillElement(
          context,
          goal,
          confirmedActionSignature: confirmedActionSignature,
        );
      case 'writeMessage':
        return _writeMessage(
          goal,
          confirmedActionSignature: confirmedActionSignature,
        );
      case 'sendMessage':
        return _sendMessage(
          goal,
          executionId: context.execution.executionId,
          confirmedActionSignature: confirmedActionSignature,
          executionIntent: executionIntent,
        );
      case 'writeQuery':
        return _writeQuery(
          goal,
          executionId: context.execution.executionId,
          confirmedActionSignature: confirmedActionSignature,
        );
      case 'submitSearch':
        return _submitSearch(
          goal,
          executionId: context.execution.executionId,
          confirmedActionSignature: confirmedActionSignature,
        );
      case 'selectResult':
        return _selectResult(
          goal,
          executionId: context.execution.executionId,
          confirmedActionSignature: confirmedActionSignature,
        );
      case 'readScreen':
        return _readScreen();
      case 'shareContent':
        return _shareContentStep(step, values);
      case 'linux_list_files':
        return _linuxStep(
          step,
          values,
          tool: 'linux.list',
          confirmedActionSignature: confirmedActionSignature,
        );
      case 'linux_read_file':
        return _linuxStep(
          step,
          values,
          tool: 'linux.readFile',
          confirmedActionSignature: confirmedActionSignature,
        );
      case 'linux_write_file':
        return _linuxStep(
          step,
          values,
          tool: 'linux.writeFile',
          confirmedActionSignature: confirmedActionSignature,
        );
      case 'linux_run_command':
        return _linuxStep(
          step,
          values,
          tool: 'linux.run',
          confirmedActionSignature: confirmedActionSignature,
        );
      default:
        return const TaskStepResult(
          status: TaskStepStatus.needsMoreEvidence,
          reason: 'semántica desconocida',
        );
    }
  }
}
