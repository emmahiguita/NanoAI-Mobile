import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_inappwebview/flutter_inappwebview.dart'
    show InAppWebViewController;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/model_path_support.dart';
import '../../../core/router/app_router.dart';
import '../../../core/linux/linux_distribution_registry.dart';
import '../../../core/services/generative_inference_port.dart'
    show CloudGenerativeInferenceAdapter;
import '../../../core/services/nano_runtime_api.dart';
import '../../../core/services/runtime_engine.dart';
import '../../../core/services/remote_inference_config.dart';
import '../../../core/services/rootfs_manager.dart';
import '../../../core/services/shell_executor.dart';
import '../../../core/services/shell_executor_linux_backend.dart';
import '../../../core/services/desktop_linux_execution_backend.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/providers/chat_provider.dart';
import '../../../core/tools/domain/tool_definition.dart' show AgentCallerRole;
import '../../../core/tools/domain/tool_input.dart'
    show AgentIdentity, ToolExecutionEnvironment, ToolRequest;
import '../application/conversation_pipeline_providers.dart'
    show formalToolRouterProvider;
import '../../models/application/models_provider.dart';
import '../domain/automation_policy.dart';
import 'business/business_facts_providers.dart';
import 'business/fact_selector.dart';
import 'messaging/conv_turn_state.dart'
    show
        clientContextBlockForTurn,
        contextSignalsFor,
        conversationStateNotifierProvider,
        isPureGreeting;
import 'messaging/messaging_package.dart';
import 'language/runtime_personal_live_context.dart';
import 'messaging/tone_profile_providers.dart';
import 'messaging/conversation_memory.dart'
    show ConversationMemoryStore, SqliteConversationMemoryStore;
import 'messaging/conversation_assignment_store.dart';
import 'model/automation_model_resolver.dart';
import 'model/draft_writer.dart';
import 'platform/linux_tool_adapter.dart';
import 'execution/action_path_router.dart';
import 'execution/action_verifier.dart';
import 'execution/platform_verification_router.dart';
import 'execution/agent_executor.dart';
import 'execution/agent_tool_dispatcher.dart';
import 'execution/handlers/desktop_linux_tool_handler.dart';
import 'execution/capability_router_provider.dart';
import '../../browser_ai/application/browser_ai_gateway.dart';
import '../../browser/application/browser_devtools_telemetry.dart';
import '../../browser/application/browser_pc7_service.dart';
import '../../browser/application/nano_youtube_voice_bridge.dart';
import '../../browser/application/browser_tab_notifier.dart';
import '../../browser/application/browser_webview_registry.dart';
import '../../browser/domain/browser_service_inspector_script.dart';
import 'memory/experience_cache.dart';
import 'memory/object_memory.dart';
import 'memory/verified_transition_memory.dart';
import 'execution/goal_verifier.dart';
import 'execution/nano_flow.dart';
import 'execution/stability_gate.dart';
import 'execution/tool_registry.dart';
import 'orchestration/execution_journal.dart';
import 'platform/nano_system_api.dart';
import 'system/app_capability_registry.dart';
import 'system/app_launch_resolver.dart';
import 'system/capability_probes.dart';
import 'system/installed_app_catalog.dart';
import 'system/system_graph.dart';
import 'system/system_intent_launcher.dart';
import 'system/system_inventory.dart';
import 'system/universal_capability_detector.dart';
import 'task/task_execution_memory.dart';
import 'benchmark/automation_benchmark_runner.dart';
import 'agent_tools/registry/tool_registry.dart' show DynamicToolRegistry;
import 'execution/event_driven_waiter.dart';
import 'perception/healing/surface_auto_healer.dart';
import 'workflow/workflow_executor.dart';
import 'perception/mux/accessibility_perception_source.dart';
import 'perception/mux/object_memory_perception_source.dart';
import 'perception/mux/ocr_perception_source.dart';
import 'perception/mux/mlkit_vision_backend.dart';
import 'perception/mux/vision_perception_source.dart';
import 'perception/mux/perception_source.dart';
import 'perception/mux/visual_resource_policy.dart';
import 'perception/nano_snapshot.dart';
import 'perception/perception_mux.dart';
import 'perception/current_situation.dart';
import 'perception/semantic/screen_graph.dart';
import 'perception/surface_classifier.dart';
import 'platform/nano_ocr_api.dart';
import 'governance/action_governance_pipeline.dart';
import 'privilege/shizuku_availability.dart';
import 'privilege/shizuku_native_provider.dart';
import 'governance/intent_firewall.dart';
import 'governance/pre_action_critic.dart';
import 'governance/privilege_broker.dart';
import 'planning/candidate_first_planner.dart';
import 'planning/koog_shadow.dart' show KoogShadowObserver;
import 'planning/koog_supervisor.dart' show KoogSupervisor, LlmKoogSupervisor;
import 'planning/candidates/candidate_generator.dart';
import 'planning/candidates/candidate_providers.dart';
import 'model/automation_model.dart'
    show AutomationModelMode, AutomationModelRole;
import 'notifications/notification_draft_writer.dart';
import '../personal_agent/application/persona_context.dart'
    show personaContextProvider;
import '../personal_agent/application/external_response_experience_learning_service.dart';
import '../personal_agent/domain/conversation_agent_role.dart'
    show routeConversationAgent;
import 'planning/candidates/notification_candidate_provider.dart';
import 'planning/candidates/notification_data_candidate_provider.dart';
import 'planning/candidates/candidate_ranker.dart';
import 'planning/candidates/candidate_selection_engine.dart';
import 'planning/candidates/candidate_selector.dart';
import 'planning/candidates/candidate_tool_call_adapter.dart';
import 'planning/candidates/koog_candidate_selector.dart';
import 'planning/candidates/screen_graph_candidate_provider.dart';
import 'planning/candidates/linux_candidate_provider.dart';

import 'planning/deterministic_catalog.dart';
import 'skills/approved_skill_candidate_provider.dart';
import 'skills/nano_skill.dart';
import 'skills/nano_skills.dart';
import 'skills/skill_extractor.dart';
import 'skills/skill_store.dart';
import 'system/system_intent_catalog.dart';
import 'dart:async' show unawaited;
import 'dart:io' show Platform;
import 'platform/desktop_system_inventory.dart';
import 'mcp/local_device_mcp_client.dart';
import 'mcp/mcp_client_port.dart' show McpTransportKind;
import 'mcp/mobile_automation_mcp_client.dart';
import 'mcp/stdio_mcp_client.dart';
import 'mcp/linux_automation_mcp_client.dart';
import '../executors/linux/linux_automation_executor_provider.dart';
import 'mcp/mcp_candidate_provider.dart';
import 'mcp/mcp_connection_registry.dart';
import 'mcp/mcp_dag_executor.dart';
import 'mcp/mcp_execution_telemetry.dart';
import 'mcp/http_mcp_client.dart';
import 'mcp/mcp_server_persistence.dart';
import 'mcp/mcp_server_restorer.dart';
import 'mcp/mcp_tool_adapter.dart';
import 'mcp/mcp_tool_projection.dart';
import 'mcp/mcp_tool_registry.dart';

part 'agent_browser_dom_provider.part.dart';
part 'agent_dispatcher_provider.part.dart';
part 'agent_core_runtime_providers.part.dart';
part 'agent_mcp_tools_providers.part.dart';
part 'agent_execution_system_providers.part.dart';
part 'agent_perception_koog_providers.part.dart';
part 'agent_notification_draft_provider.part.dart';
part 'agent_candidate_planner_provider.part.dart';

/// Composition root del agente (DIP/SRP): TODAS las dependencias del agente
/// se construyen UNA vez en sus archivos `part` por dominio y se inyectan a
/// los consumidores sin instanciaciones directas en runtime.
