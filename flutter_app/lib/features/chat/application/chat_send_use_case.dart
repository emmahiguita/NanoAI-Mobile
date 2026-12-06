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
import 'chat_stream_session.dart';
import 'chat_tool_approval_use_case.dart';
import 'chat_tool_coordinator.dart';
import '../../skills/lifecycle/nano_chat_lifecycle_bridge.dart';
import '../../skills/lifecycle/nano_lifecycle_engine.dart';
import 'chat_turn_router.dart';
import 'chat_web_ai_fallback.dart';

part 'chat_send_resume.part.dart';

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

  Future<void> execute({
    required String text,
    required List<ChatAttachment> attachments,
    required int generationId,
    required String? activeModelPath,
    required String activeModel,
    required String sessionId,
    required bool engineOnline,
    required String? lastLinuxFilePath,
    required bool Function() isMounted,
    required List<ChatMessage> Function() getMessages,
    required void Function(String? newPath) onUpdateLastLinuxFilePath,
    required ChatActionListener listener,
  }) async {
    try {
      final remoteCfg = ref.read(remoteInferenceConfigProvider);
      final effectiveModelPath =
          remoteCfg.isRemote ? remoteCfg.virtualModelPath : activeModelPath;
      final effectiveModel =
          remoteCfg.isRemote ? remoteCfg.targetLabel : activeModel;
      final apiSettings = await ref.read(apiProviderSettingsStoreProvider).load();
      final apiProviderSelected =
          !remoteCfg.isRemote && apiSettings.provider != ApiProviderKind.local;
      final attachmentError = ChatAttachmentEvidence.unavailableReason(
        attachments,
        allowRemoteMultimodal: apiProviderSelected || remoteCfg.usesCloudApi,
      );
      if (attachmentError != null) {
        listener.onTurnError(attachmentError);
        return;
      }
      final sw = Stopwatch()..start();
      final routeRes = await turnRouter.tryRoute(
        text: text, coordinator: coordinator,
        engineOnline: engineOnline || remoteCfg.isRemote,
        activeModelPath: effectiveModelPath, lastLinuxFilePath: lastLinuxFilePath,
        preferConfiguredApi: apiProviderSelected || remoteCfg.isRemote,
        hasAttachments: attachments.isNotEmpty, chatHistory: getMessages(),
        browserAiGateway: ref.read(browserAiGatewayProvider),
        engine: ref.read(runtimeEngineProvider.notifier).client,
      );
      sw.stop();
      if (!streamSession.isGenerationCurrent(generationId, isMounted())) return;
      if (routeRes.isHandled) {
        NanoChatLifecycleBridge.observeRoutedTurn(
          engine: ref.read(nanoLifecycleEngineProvider),
          userText: text, result: routeRes, elapsedMs: sw.elapsedMilliseconds,
        );
        if (routeRes.updatedLastLinuxFilePath != null) {
          onUpdateLastLinuxFilePath(routeRes.updatedLastLinuxFilePath);
        }
        if (routeRes.isPaused) {
          toolCoordinator.pauseFromRoute(routeRes, text);
          listener.onToolPaused(routeRes.pauseTool, routeRes.pauseDescription);
          return;
        }
        if (routeRes.message != null) {
          await _emitRoutedMessage(
            message: routeRes.message!, generationId: generationId,
            isMounted: isMounted, listener: listener,
          );
          return;
        }
      }
      final imagePaths = [
        for (final a in attachments)
          if (a.kind == ChatAttachmentKind.photo && (a.mediaPath?.trim().isNotEmpty ?? false)) a.mediaPath!.trim(),
      ];
      if (apiProviderSelected) {
        final canFallback = ChatResilienceGuard.instance.canCascadeToLocal(effectiveModelPath);
        final ok = await _apiHandler.execute(
          ref: ref, prompt: _promptWithAttachments(text, attachments), imagePaths: imagePaths,
          getMessages: getMessages, apiSettings: apiSettings, generationId: generationId,
          isMounted: isMounted, streamSession: streamSession, listener: listener, allowFallback: canFallback,
        );
        if (ok || !canFallback) return;
      }
      if (effectiveModelPath?.trim().isNotEmpty != true) {
        await _webAiFallback.handleFallback(
          gateway: ref.read(browserAiGatewayProvider), text: text, listener: listener,
          generationId: generationId, isMounted: isMounted, streamSession: streamSession,
        );
        return;
      }
      final engine = ref.read(runtimeEngineProvider.notifier);
      final ready = await engine.ensureReady(modelPath: effectiveModelPath);
      if (!streamSession.isGenerationCurrent(generationId, isMounted())) return;
      if (!ready) {
        if (!apiProviderSelected && apiSettings.hasApiKey) {
          await _apiHandler.execute(
            ref: ref, prompt: _promptWithAttachments(text, attachments), imagePaths: imagePaths,
            getMessages: getMessages, apiSettings: apiSettings, generationId: generationId,
            isMounted: isMounted, streamSession: streamSession, listener: listener,
          );
          return;
        }
        listener.onEngineError(
          errorText: 'El motor ${remoteCfg.isRemote ? remoteCfg.targetLabel : engine.currentBackendType.name} no está listo: ${engine.reason ?? "verifica su configuración"}.',
          degraded: engine.phase == EnginePhase.degraded, engineOnline: engine.isLive,
        );
        return;
      }
      listener.onEngineReady();
      await resumeInference(
        text: text, trace: const [], attachments: attachments, generationId: generationId,
        activeModel: effectiveModel, sessionId: sessionId, isMounted: isMounted,
        getMessages: getMessages, listener: listener,
      );
    } on ApiProviderException catch (error) {
      if (streamSession.isGenerationCurrent(generationId, isMounted())) listener.onTurnError(error.message);
    } catch (e, st) {
      if (streamSession.isGenerationCurrent(generationId, isMounted())) {
        debugPrint('[ChatSendUseCase] Error preparando turno: $e\n$st');
        listener.onTurnError('No se pudo completar la operación solicitada: $e');
      }
    }
  }
}
