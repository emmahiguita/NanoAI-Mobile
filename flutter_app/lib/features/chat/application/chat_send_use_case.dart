// chat_send_use_case.dart — Caso de uso principal de envío y enrutamiento del chat (< 199 líneas).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/features/automation/application/automation_coordinator.dart';
import 'package:nanoai/features/automation/application/automation_coordinator_provider.dart';
import 'package:nanoai/features/automation/engine/agent_dependencies.dart';
import 'package:nanoai/features/automation/engine/execution/agent_tool_dispatcher.dart';
import 'package:nanoai/features/automation/engine/skills/prompt_skill_provider.dart';
import 'package:nanoai/features/browser_ai/application/browser_ai_gateway.dart';

import '../../../core/models/chat_models.dart';
import '../../../core/providers/api_provider_service_provider.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/services/api_provider_service.dart';
import '../../../core/services/remote_inference_config.dart';
import '../../../core/services/runtime_engine.dart';
import '../domain/chat_context_builder.dart';
import '../domain/chat_mcp_tool_context.dart';
import 'chat_action_listener.dart';
import 'chat_api_turn_handler.dart';
import 'chat_attachment_evidence.dart';
import 'chat_inference_coordinator.dart';
import 'chat_progressive_reveal.dart';
import 'chat_resilience_guard.dart';
import 'chat_slash_command_router.dart';
import 'chat_stream_session.dart';
import 'chat_tool_approval_use_case.dart';
import 'chat_tool_coordinator.dart';
import '../../skills/lifecycle/nano_chat_lifecycle_bridge.dart';
import '../../skills/lifecycle/nano_lifecycle_engine.dart';
import '../../terminal/agy_bridge_server.dart';
import 'chat_turn_router.dart';
import 'chat_video_fast_path.dart';
import 'chat_web_ai_fallback.dart';

part 'chat_send_resume.part.dart';
part 'chat_send_execute.part.dart';

class ChatSendUseCase {
  final ChatTurnRouter turnRouter;
  final ChatInferenceCoordinator inferenceCoordinator;
  final ChatToolCoordinator toolCoordinator;
  final ChatStreamSession streamSession;
  final Ref ref;
  final AutomationCoordinator coordinator;
  final ChatWebAiFallback _webAiFallback = const ChatWebAiFallback();
  final ChatApiTurnHandler _apiHandler = const ChatApiTurnHandler();
  late final ChatToolApprovalUseCase _approvalUseCase;

  ChatSendUseCase({
    required this.turnRouter,
    required this.inferenceCoordinator,
    required this.toolCoordinator,
    required this.streamSession,
    required this.ref,
    required this.coordinator,
  }) {
    _approvalUseCase = ChatToolApprovalUseCase(
      coordinator: coordinator,
      toolCoordinator: toolCoordinator,
      streamSession: streamSession,
      sendUseCase: this,
    );
  }

  factory ChatSendUseCase.create({
    required Ref ref,
    required AgentToolDispatcher tools,
    required AutomationCoordinator? coordinator,
  }) {
    final stream = ChatStreamSession();
    final toolCoord = ChatToolCoordinator();
    final resolved = (coordinator ?? ref.read(automationCoordinatorProvider))!;
    return ChatSendUseCase(
      turnRouter: const ChatTurnRouter(),
      inferenceCoordinator: ChatInferenceCoordinator(
        streamSession: stream,
        toolCoordinator: toolCoord,
        contextBuilder: const ChatContextBuilder(),
        tools: tools,
        coordinator: resolved,
        engine: ref.read(runtimeEngineProvider.notifier).client,
        mcpContextFor: (query) => _discoverMcpContext(ref, query),
        skillContextFor: (query) => _loadSkillContext(ref, query),
      ),
      toolCoordinator: toolCoord,
      streamSession: stream,
      ref: ref,
      coordinator: resolved,
    );
  }
}
