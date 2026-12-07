import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/providers/settings_provider.dart';
import 'package:nanoai/core/services/nano_runtime_api.dart';
import 'package:nanoai/core/services/runtime_engine.dart';
import 'package:nanoai/features/automation/engine/agent_dependencies.dart';
import 'package:nanoai/features/automation/engine/business/business_facts_providers.dart';
import 'package:nanoai/features/automation/engine/messaging/conv_turn_state.dart';
import 'package:nanoai/features/automation/engine/messaging/tone_profile_providers.dart';
import 'package:nanoai/features/automation/engine/execution/agent_tool_dispatcher.dart'
    show ToolCall, ToolExecutionStatus, ToolOutcome;
import 'package:nanoai/features/automation/engine/memory/object_memory.dart';
import 'package:nanoai/features/automation/engine/orchestration/task_decomposer.dart';
import 'package:nanoai/features/automation/engine/orchestration/commit_guard.dart';
import 'package:nanoai/features/automation/engine/orchestration/execution_journal.dart'
    show ExecutionJournalEntry;
import 'package:nanoai/features/automation/engine/orchestration/task_orchestrator.dart';
import 'package:nanoai/features/automation/engine/orchestration/task_plan.dart'
    show TaskActionResult, TaskActionStatus;
import 'package:nanoai/features/automation/engine/orchestration/task_planner.dart';
import 'package:nanoai/features/automation/engine/planning/deterministic_catalog.dart'
    show defaultDeterministicCatalog;
import 'package:nanoai/features/automation/engine/perception/mux/perception_contracts.dart';
import 'package:nanoai/features/automation/engine/perception/semantic/screen_graph.dart';
import 'package:nanoai/features/automation/engine/perception/surface_resolvers.dart';
import 'package:nanoai/features/automation/engine/perception/healing/assisted_learning_service.dart';
import 'package:nanoai/features/automation/engine/perception/search_result_resolver.dart';
import 'package:nanoai/features/automation/personal_agent/application/conversation_ownership_store.dart';
import 'package:nanoai/features/automation/personal_agent/application/persona_context.dart';
import 'package:nanoai/features/automation/personal_agent/domain/conversation_agent_message_classifier.dart'
    show isCorrectionMessage;

import 'package:nanoai/features/automation/engine/scheduling/contact_rate_limiter.dart';
import 'package:nanoai/features/automation/engine/scheduling/event_dedupe_store.dart';
import 'package:nanoai/features/automation/engine/scheduling/burst_turn_gate.dart';
import 'package:nanoai/features/automation/engine/scheduling/burst_durability.dart'
    show BurstShadowStore;
import 'package:nanoai/features/automation/engine/scheduling/notification_event_router.dart';
import 'package:nanoai/features/automation/engine/scheduling/turn_supersede_guard.dart';
import 'package:nanoai/features/automation/engine/scheduling/rule_registry.dart';
import 'package:nanoai/features/automation/engine/scheduling/time_tick_scheduler.dart';
import 'package:nanoai/features/automation/engine/system/installed_app_catalog.dart';
import 'package:nanoai/features/automation/engine/messaging/pending_reply.dart';
import 'package:nanoai/features/automation/engine/messaging/pending_reply_store.dart';
import 'package:nanoai/features/automation/engine/storage/automation_db_store_client.dart';

import 'package:nanoai/features/skills/lifecycle/nano_background_mission_runner.dart';
import '../ledger/action_ledger_provider.dart';
import 'automation_coordinator.dart';
import 'automation_planner_provider.dart';
// Import permite usar el pipeline aquí; export mantiene sus consumidores previos.
// Las directivas Dart deben ir antes de declarar providers.
import 'conversation_pipeline_providers.dart';
export 'conversation_pipeline_providers.dart';

part 'automation_coordinator_task.part.dart';
part 'automation_coordinator_task_ui.part.dart';
part 'automation_coordinator_runtime_stores.part.dart';
part 'automation_coordinator_live_sources.part.dart';

/// Coordinator del módulo con el planner LLM REAL inyectado — el motor
/// AUTÓNOMO reutilizable. Las fuentes de objetivo (chat, notificaciones, voz,
/// eventos, scheduler, C10+) consumen este provider para invocar el MISMO
/// motor con `execute(goal)`. Es la fuente de verdad de la DI del módulo.
final Provider<AutomationCoordinator>
automationCoordinatorProvider = Provider<AutomationCoordinator>((ref) {
  // Observación de la pantalla actual (Accessibility → ScreenGraph). Fuente
  // ÚNICA del snapshot para los resolvers de superficie y la verificación de
  // envío, evitando duplicar el boilerplate snapshot→ScreenGraph.
  Future<ScreenGraph?> currentGraph() async {
    final snap = await ref.read(agentExecutorProvider).snapshot();
    if (snap == null || snap.isEmpty) return null;
    return ScreenGraph.fromSnapshot(snap);
  }

  TaskActionResult taskActionFrom(ToolCall call, ToolOutcome outcome) {
    if (outcome.needsConfirmation) {
      return TaskActionResult(
        status: TaskActionStatus.needsConfirmation,
        reason: outcome.feedback,
        actionSignature: call.confirmationSignature,
      );
    }
    final status = switch (outcome.executionStatus) {
      ToolExecutionStatus.completed => TaskActionStatus.completed,
      ToolExecutionStatus.completedUnverified =>
        TaskActionStatus.completedUnverified,
      ToolExecutionStatus.outcomeUnknown => TaskActionStatus.outcomeUnknown,
      ToolExecutionStatus.failed => TaskActionStatus.failed,
      ToolExecutionStatus.notExecuted => TaskActionStatus.denied,
    };
    return TaskActionResult(status: status, reason: outcome.feedback);
  }

  Future<TaskActionResult> runTaskTool(
    ToolCall call, {
    String? confirmedActionSignature,
    String? semanticAction,
    String? executionId,
    ExecutionJournalEntry? executionIntent,
  }) async {
    final dispatcher = ref.read(agentDispatcherProvider);
    final confirmed = confirmedActionSignature == call.confirmationSignature;
    final ownerExecutionId = executionId ?? executionIntent?.runId;
    final outcome = semanticAction == null
        ? await dispatcher.runToolGuarded(
            call,
            confirmed: confirmed,
            executionId: ownerExecutionId,
          )
        : await dispatcher.runSemanticToolGuarded(
            call,
            semanticAction: semanticAction,
            confirmed: confirmed,
            executionId: ownerExecutionId,
            executionIntent: executionIntent,
          );
    return taskActionFrom(call, outcome);
  }

  return AutomationCoordinator(
    dispatcher: ref.watch(agentDispatcherProvider),
    mode: () => ref.read(settingsProvider).agentAutomationMode,
    cache: ref.watch(experienceCacheProvider),
    flowExecutor: ref.watch(nanoFlowExecutorProvider),
    ledger: ref.watch(actionLedgerProvider),
    planner: ref.watch(llmAutomationPlannerProvider),
    verifyGoal: ref.watch(goalVerifierProvider).verify,
    catalog: defaultDeterministicCatalog,
    objectMemory: const NanoObjectMemory(),
    // A13.6: compartir la instancia de memoria actualizada con el PerceptionMux
    // (vía el notifier), eliminando el split-brain.
    onMemoryUpdate: (m) => ref.read(objectMemoryProvider.notifier).replace(m),
    // A8: percepción orquestada real (accesibilidad vía ScreenGraph).
    perceptionMux: ref.watch(perceptionMuxProvider),
    // A2: resuelve "abre <app>" con package REAL del PackageManager.
    appLaunch: ref.watch(appLaunchResolverProvider),
    // A13.5: planificador Candidate-First de producción (0 LLM goals conocidos).
    candidateFirst: ref.watch(candidateFirstPlannerProvider),
    // A15.0: orquestador cross-app multi-paso con data flow tipado (0 LLM).
    taskPlanner: const TaskPlanner(),
    taskOrchestrator: _buildTaskOrchestrator(ref, currentGraph, runTaskTool),
    // A15.2: descomposición template determinista + LLM validado.
    taskDecomposer: LlmTaskDecomposer(
      client: ref.read(runtimeEngineProvider.notifier).client,
      resolver: ref.watch(automationModelResolverProvider),
      ensureReady: (path) =>
          ref.read(runtimeEngineProvider.notifier).ensureReady(modelPath: path),
    ),
  );
});
