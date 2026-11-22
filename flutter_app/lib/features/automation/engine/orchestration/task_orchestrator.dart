/// A15.0 — TaskOrchestrator: ejecuta un TaskPlan paso a paso, transportando
/// TaskValues TIPADOS entre dominios.
///
/// NO es un segundo AutomationCoordinator ni un workflow engine libre. Cada paso
/// es semántico; la ejecución efectiva se delega a fuentes inyectadas (que a su
/// vez pasan por el pipeline Candidate-First + governance + verificación).
library;

import 'package:share_plus/share_plus.dart';

import '../execution/event_driven_waiter.dart';
import '../memory/verified_transition_memory.dart';
import '../notifications/notification_object.dart';
import '../notifications/observed_data_extractor.dart';
import '../navigation/goal_directed_navigator.dart';
import '../navigation/navigation_decision.dart';
import '../navigation/navigation_goal.dart';
import '../navigation/navigation_history.dart';
import '../navigation/navigation_transition_verifier.dart';
import '../perception/current_situation.dart';
import '../perception/mux/perception_result.dart';
import '../perception/nano_selector.dart';
import '../perception/search_result_resolver.dart';
import '../perception/semantic/nano_ui_object.dart';
import '../perception/semantic/screen_graph.dart';
import '../perception/surface_resolvers.dart';
import '../planning/generic_ui_intent_parser.dart';
import '../planning/message_intent_parser.dart';
import '../governance/action_confirmation.dart';
import '../voice/execution_cancellation.dart';
import 'automation_context.dart';
import 'automation_run.dart';
import 'commit_guard.dart';
import 'execution_journal.dart';
import 'task_plan.dart';
import 'task_step_vocabulary.dart';

part 'task_orchestrator_types.dart';
part 'task_orchestrator_resume.dart';
part 'task_orchestrator_runner.dart';
part 'task_orchestrator_context.dart';
part 'task_orchestrator_snapshot.dart';
part 'task_orchestrator_steps.dart';
part 'task_orchestrator_data_steps.dart';
part 'task_orchestrator_share_steps.dart';
part 'task_orchestrator_open_conversation.dart';
part 'task_orchestrator_nav_perception.dart';
part 'task_orchestrator_nav_exec.dart';
part 'task_orchestrator_actions.dart';
part 'task_orchestrator_messaging_actions.dart';
part 'task_orchestrator_search_write.dart';
part 'task_orchestrator_search_select.dart';
part 'task_orchestrator_navigation.dart';
part 'task_orchestrator_perception.dart';

class TaskOrchestrator {
  TaskOrchestrator({
    required Future<List<dynamic>> Function() listNotifications,
    required TaskOpenUrl openUrl,
    required TaskWriteFile writeFile,
    TaskLaunchApp? launchApp,
    TaskTap? tap,
    TaskWriteText? writeText,
    TaskSubmitInput? submitInput,
    TaskBack? back,
    TaskSwipe? swipe,
    // GAP-06: steps linux.* en planes multi-paso.
    TaskLinuxRun? linuxRun,
    TaskResolveAppPackage? resolveAppPackage,
    CurrentSituationSource? currentSituationSource,
    TaskTargetPerception? targetPerception,
    AutomationMemorySource? memorySource,
    VerifiedTransitionMemory? memory,
    GoalDirectedNavigator navigator = const GoalDirectedNavigator(),
    NavigationTransitionVerifier transitionVerifier =
        const NavigationTransitionVerifier(),
    Future<String?> Function()? resolveInputSurface,
    Future<String?> Function(String kind)? resolveInputSurfaceFor,
    Future<String?> Function(String kind)? resolveActionSurface,
    Future<ResultResolution?> Function(ResultTarget target)? resolveResult,
    Future<String?> Function()? readVisibleText,
    Future<int?> Function()? detectSearchResults,
    CommitGuard? commitGuard,
    ExecutionJournal? journal,
    void Function(ExecutionJournalEntry verifiedEntry)? onVerifiedStep,
    this.maxAttemptsPerStep = 2,
    this.maxReplansPerTask = 2,
  }) : _onVerifiedStep = onVerifiedStep,
       _listNotifications = listNotifications,
       _openUrl = openUrl,
       _writeFile = writeFile,
       _launchApp = launchApp,
       _tap = tap,
       _writeText = writeText,
       _submitInput = submitInput,
       _back = back,
       _swipe = swipe,
       _linuxRun = linuxRun,
       _resolveAppPackage = resolveAppPackage,
       _currentSituationSource = currentSituationSource,
       _targetPerception = targetPerception,
       _memorySource = memorySource,
       _memory = memory,
       _navigator = navigator,
       _transitionVerifier = transitionVerifier,
       _resolveInputSurfaceFor =
           resolveInputSurfaceFor ??
           (resolveInputSurface == null ? null : (_) => resolveInputSurface()),
       _resolveActionSurface = resolveActionSurface,
       _resolveResult = resolveResult,
       _readVisibleText = readVisibleText,
       _detectSearchResults = detectSearchResults,
       _commitGuard = commitGuard,
       _journal = journal;

  final Future<List<dynamic>> Function() _listNotifications;
  final TaskOpenUrl _openUrl;
  final TaskWriteFile _writeFile;

  /// A15.4 — fuentes UI (delegan al dispatcher/ScreenGraph).
  final TaskLaunchApp? _launchApp;
  final TaskTap? _tap;
  final TaskWriteText? _writeText;
  final TaskSubmitInput? _submitInput;
  final TaskBack? _back;
  final TaskSwipe? _swipe;

  /// GAP-06 — steps linux.* en planes multi-paso (ejecutable + args tipados).
  final TaskLinuxRun? _linuxRun;

  final TaskResolveAppPackage? _resolveAppPackage;
  final CurrentSituationSource? _currentSituationSource;
  final TaskTargetPerception? _targetPerception;
  final AutomationMemorySource? _memorySource;
  final VerifiedTransitionMemory? _memory;
  final GoalDirectedNavigator _navigator;
  final NavigationTransitionVerifier _transitionVerifier;

  /// Variante con intención explícita (`message`/`search`). La usan los flujos
  /// que mutan un campo para no confundir compositor y buscador.
  final Future<String?> Function(String kind)? _resolveInputSurfaceFor;
  final Future<String?> Function(String kind)? _resolveActionSurface;

  /// T2.9-select — resolución grounded de un resultado observado (ordinal/texto).
  /// null = sin fuente de resolución; el paso devuelve needsMoreEvidence.
  final Future<ResultResolution?> Function(ResultTarget target)? _resolveResult;

  /// T2.9-verify — texto visible de la pantalla (fingerprint de snapshot, para
  /// detectar cambio PRE/POST). null = sin observación → completedUnverified.
  final Future<String?> Function()? _readVisibleText;

  /// T2.9-verify — nº de resultados de búsqueda detectados en pantalla.
  /// null = sin observación.
  final Future<int?> Function()? _detectSearchResults;
  final CommitGuard? _commitGuard;
  final ExecutionJournal? _journal;

  /// Notificación post-verificación (best-effort): la usa el extractor de
  /// skills para convertir trazas VERIFICADAS en drafts. Jamás bloquea ni
  /// falla la ejecución (se invoca en try silencioso).
  final void Function(ExecutionJournalEntry verifiedEntry)? _onVerifiedStep;

  /// A15.1 — presupuesto de recuperación acotado.
  final int maxAttemptsPerStep;
  final int maxReplansPerTask;

  /// Ejecuta el plan en orden topológico con recuperación ACOTADA (A15.1).
  Future<List<TaskStepResult>> run(
    TaskPlan plan, {
    AutomationRun? run,
    ExecutionCancellationToken? cancel,
    ActionConfirmation? confirmation,
    String? executionId,
  }) => _validateAndRunPlan(
    plan,
    run: run,
    cancel: cancel,
    confirmation: confirmation,
    executionId: executionId,
  );
}
