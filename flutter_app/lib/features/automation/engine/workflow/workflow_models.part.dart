part of 'workflow_executor.dart';

/// Estado de ejecución de un workflow multi-paso.
enum WorkflowStatus {
  inProgress,
  completed,
  failed,
  secureSurfaceDetected,
  needsConfirmation,
  aborted,
}

/// Definición de un paso dentro de un workflow.
class WorkflowStep {
  final String id;
  final String description;
  final ToolCall toolCall;
  final String? targetPackage;
  final ActionExpectation? expectation;
  final bool requiresForeground;

  const WorkflowStep({
    required this.id,
    required this.description,
    required this.toolCall,
    this.targetPackage,
    this.expectation,
    this.requiresForeground = true,
  });
}

/// Objetivo o misión multi-paso para el orquestador.
class WorkflowGoal {
  final String id;
  final String title;
  final String? targetPackage;
  final List<WorkflowStep> steps;
  final GoalExpectation? finalExpectation;

  const WorkflowGoal({
    required this.id,
    required this.title,
    this.targetPackage,
    required this.steps,
    this.finalExpectation,
  });
}

/// Resultado de la ejecución de un paso individual.
class WorkflowStepResult {
  final WorkflowStep step;
  final ToolOutcome outcome;
  final EventWaitResult? eventWait;
  final bool verified;
  final String summary;

  const WorkflowStepResult({
    required this.step,
    required this.outcome,
    this.eventWait,
    required this.verified,
    required this.summary,
  });

  bool get isSuccess =>
      !outcome.executionFailed && !outcome.needsConfirmation && verified;
}

/// Informe final estructurado de la ejecución de un workflow.
class WorkflowReport {
  final String goalId;
  final String title;
  final WorkflowStatus status;
  final List<WorkflowStepResult> stepsExecuted;
  final Duration elapsed;
  final String summary;

  const WorkflowReport({
    required this.goalId,
    required this.title,
    required this.status,
    required this.stepsExecuted,
    required this.elapsed,
    required this.summary,
  });

  bool get isCompleted => status == WorkflowStatus.completed;
  bool get isSecureSurface => status == WorkflowStatus.secureSurfaceDetected;
}
