part of 'task_orchestrator.dart';

/// Firmas de callbacks tipados que [TaskOrchestrator] delega hacia el runtime
/// de automatización (URL, archivos, UI, Linux y percepción).

typedef TaskOpenUrl =
    Future<TaskActionResult> Function(
      String url, {
      String? confirmedActionSignature,
      String? semanticAction,
    });
typedef TaskWriteFile =
    Future<TaskActionResult> Function(
      String path,
      String content, {
      String? confirmedActionSignature,
      String? semanticAction,
    });
typedef TaskLaunchApp =
    Future<TaskActionResult> Function(
      String appName, {
      String? confirmedActionSignature,
      String? semanticAction,
    });
typedef TaskTap =
    Future<TaskActionResult> Function(
      String selector, {
      String? confirmedActionSignature,
      String? semanticAction,
      String? executionId,
      ExecutionJournalEntry? executionIntent,
    });
typedef TaskWriteText =
    Future<TaskActionResult> Function(
      String selector,
      String text, {
      String? confirmedActionSignature,
      String? semanticAction,
    });
typedef TaskBack =
    Future<TaskActionResult> Function({
      String? confirmedActionSignature,
      String? semanticAction,
    });
typedef TaskSwipe = Future<TaskActionResult> Function(String direction);
typedef TaskSubmitInput =
    Future<TaskActionResult> Function({String expectedPackageName});
typedef TaskResolveAppPackage = Future<String?> Function(String appReference);
typedef TaskTargetPerception =
    Future<PerceptionResult> Function(String concept, String packageName);

/// Steps `linux.*` en planes multi-paso del [TaskOrchestrator].
typedef TaskLinuxRun =
    Future<TaskActionResult> Function(
      String command,
      List<String> arguments, {
      String? cwd,
      String? confirmedActionSignature,
      String? semanticAction,
    });

bool _isCommitInFlight(ExecutionJournalStatus status) =>
    status == ExecutionJournalStatus.executing ||
    status == ExecutionJournalStatus.executed ||
    status == ExecutionJournalStatus.verifying;

int _runSequence = 0;
String _newRunId() =>
    'task-${DateTime.now().microsecondsSinceEpoch}-${++_runSequence}';
