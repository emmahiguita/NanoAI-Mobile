/// AutomationCoordinator — único dueño del CICLO DE EJECUCIÓN de
/// automatización (SRP/DIP).
///
/// Qué hace: recibe un objetivo y coordina su resolución determinista o vía
/// LLM, ejecución gobernada, verificación y trazabilidad en el ledger.
/// Cómo funciona: inyecta sus dependencias y delega planeación, métricas,
/// ejecución de planes/tools y mapeo de resultados a sus archivos `part`.
library;

import 'package:flutter/foundation.dart' show debugPrint;

import 'package:nanoai/features/automation/engine/execution/agent_tool_dispatcher.dart';
import 'package:nanoai/features/automation/engine/planning/automation_planner.dart';
import 'package:nanoai/features/automation/engine/memory/experience_cache.dart';
import 'package:nanoai/features/automation/engine/memory/object_memory.dart';
import 'package:nanoai/features/automation/engine/perception/perception_mux.dart';
import 'package:nanoai/features/automation/engine/planning/deterministic_catalog.dart';
import 'package:nanoai/features/automation/engine/trust/instruction_trust.dart';
import 'package:nanoai/features/automation/engine/execution/goal_verifier.dart';
import 'package:nanoai/features/automation/engine/execution/nano_flow.dart';
import 'package:nanoai/features/automation/engine/system/app_launch_resolver.dart';
import 'package:nanoai/features/automation/engine/browser/web_search_resolver.dart';
import 'package:nanoai/features/automation/engine/governance/action_governance_pipeline.dart';
import 'package:nanoai/features/automation/engine/governance/intent_spec.dart';
import 'package:nanoai/features/automation/engine/planning/candidate_first_planner.dart';
import 'package:nanoai/features/automation/engine/orchestration/task_decomposer.dart';
import 'package:nanoai/features/automation/engine/orchestration/task_orchestrator.dart';
import 'package:nanoai/features/automation/engine/orchestration/task_plan.dart';
import 'package:nanoai/features/automation/engine/orchestration/task_planner.dart';
import 'package:nanoai/features/automation/engine/orchestration/automation_run.dart';
import 'package:nanoai/features/automation/engine/voice/execution_cancellation.dart';
import 'package:nanoai/features/automation/engine/planning/whatsapp_intent_parser.dart';

import '../domain/automation_goal.dart';
import '../domain/automation_policy.dart';
import '../domain/automation_result.dart';
import '../benchmark/c14_metrics.dart';
import '../engine/capabilities/reply_intent_vocabulary.dart';
import '../engine/execution/tool_registry.dart';
import '../engine/governance/action_confirmation.dart';
import '../engine/governance/rule_execution_authority.dart';
import '../ledger/action_ledger.dart';
import '../ledger/automation_trace.dart';

part 'automation_coordinator_cross_app.dart';
part 'automation_coordinator_execution.dart';
part 'automation_coordinator_flows.dart';
part 'automation_coordinator_tool_runs.dart';
part 'automation_coordinator_execute.dart';
part 'automation_coordinator_fallback.dart';
part 'automation_coordinator_metrics.dart';
part 'automation_coordinator_ops.dart';
part 'automation_coordinator_planning.dart';
part 'automation_coordinator_results.dart';

/// Coordinador del ciclo de ejecución. Inyecta sus dependencias (DIP).
class AutomationCoordinator {
  final ExperienceCache? _cache;
  final NanoFlowExecutor? _flowExecutor;
  final AgentToolDispatcher _dispatcher;
  final AgentAutomationMode Function() _mode;
  final ActionLedger? _ledger;
  final AutomationPlanner? _planner;
  final void Function(C14Execution)? _c14Sink;
  final Future<GoalVerification> Function(
    String goal, {
    required bool planCompleted,
    GoalExpectation? expectation,
  })? _verifyGoal;
  final DeterministicFlowCatalog? _catalog;
  NanoObjectMemory? _objectMemory;
  final PerceptionMux? _perceptionMux;
  final AppLaunchResolver? _appLaunch;
  final WebSearchResolver? _webSearchResolver;
  final CandidateFirstPlanner? _candidateFirst;
  final TaskPlanner? _taskPlanner;
  final TaskOrchestrator? _taskOrchestrator;
  final LlmTaskDecomposer? _taskDecomposer;
  final Map<String, AutomationRun> _activeRuns = {};
  final void Function(NanoObjectMemory)? _onMemoryUpdate;

  static int _seq = 0;

  AutomationCoordinator({
    required AgentToolDispatcher dispatcher,
    required AgentAutomationMode Function() mode,
    ExperienceCache? cache,
    NanoFlowExecutor? flowExecutor,
    ActionLedger? ledger,
    AutomationPlanner? planner,
    Future<GoalVerification> Function(
      String goal, {
      required bool planCompleted,
      GoalExpectation? expectation,
    })? verifyGoal,
    DeterministicFlowCatalog? catalog,
    NanoObjectMemory? objectMemory,
    PerceptionMux? perceptionMux,
    AppLaunchResolver? appLaunch,
    WebSearchResolver? webSearchResolver,
    CandidateFirstPlanner? candidateFirst,
    TaskPlanner? taskPlanner,
    TaskOrchestrator? taskOrchestrator,
    LlmTaskDecomposer? taskDecomposer,
    void Function(NanoObjectMemory)? onMemoryUpdate,
    void Function(C14Execution)? c14Sink,
  }) : _dispatcher = dispatcher,
       _mode = mode,
       _cache = cache,
       _flowExecutor = flowExecutor,
       _ledger = ledger,
       _planner = planner,
       _verifyGoal = verifyGoal,
       _catalog = catalog,
       _objectMemory = objectMemory,
       _perceptionMux = perceptionMux,
       _appLaunch = appLaunch,
       _webSearchResolver = webSearchResolver ?? const WebSearchResolver(),
       _candidateFirst = candidateFirst,
       _taskPlanner = taskPlanner,
       _taskOrchestrator = taskOrchestrator,
       _taskDecomposer = taskDecomposer,
       _onMemoryUpdate = onMemoryUpdate,
       _c14Sink = c14Sink;

  AutomationPolicy get _policy => AutomationPolicy(_mode());
  NanoObjectMemory? get objectMemorySnapshot => _objectMemory;
  String _newId() => 'auto-${DateTime.now().microsecondsSinceEpoch}-${++_seq}';

  void cancelCurrent() {
    if (_activeRuns.isNotEmpty) _activeRuns.values.last.cancellation.cancel();
  }

  bool cancelExecution(String executionId) {
    final run = _activeRuns[executionId];
    if (run == null) return false;
    run.cancellation.cancel();
    return true;
  }

  bool requiresConfirmation(String tool) => _dispatcher.requiresConfirmation(tool);
  String confirmationDescription(String tool) => _policy.confirmationDescription(tool);
  void reset() => _dispatcher.resetTurn();

  /// Clona la configuración del coordinador sustituyendo únicamente el sink de C14.
  AutomationCoordinator withSink(void Function(C14Execution)? sink) =>
      AutomationCoordinator(
        dispatcher: _dispatcher,
        mode: _mode,
        cache: _cache,
        flowExecutor: _flowExecutor,
        ledger: _ledger,
        planner: _planner,
        verifyGoal: _verifyGoal,
        catalog: _catalog,
        objectMemory: _objectMemory,
        perceptionMux: _perceptionMux,
        appLaunch: _appLaunch,
        webSearchResolver: _webSearchResolver,
        candidateFirst: _candidateFirst,
        taskPlanner: _taskPlanner,
        taskOrchestrator: _taskOrchestrator,
        taskDecomposer: _taskDecomposer,
        onMemoryUpdate: _onMemoryUpdate,
        c14Sink: sink,
      );

  /// Punto de entrada único del módulo de automatización.
  Future<AutomationResult> execute(
    AutomationGoal goal, {
    List<ToolCall>? plan,
    AutomationOptions? options,
  }) => _executeInternal(goal, plan: plan, options: options);
}
