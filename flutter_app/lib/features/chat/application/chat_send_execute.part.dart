part of 'chat_send_use_case.dart';

/// Ejecución del turno separada del ensamblado del caso de uso.
/// Mantiene el preflight de adjuntos (incluido video local) y delega el resto
/// a los mismos coordinadores ya existentes.
extension ChatSendExecute on ChatSendUseCase {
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
      // Un turno de edición de video usa el adjunto como archivo, no como
      // evidencia visual para el LLM: se permite antes de validar adjuntos.
      final videoEditTurn = ChatVideoFastPath.looksLikeVideoEdit(text);
      String? lastVideoPath;
      for (final attachment in attachments) {
        final mediaPath = attachment.mediaPath?.trim();
        if (attachment.kind == ChatAttachmentKind.video &&
            mediaPath != null &&
            mediaPath.isNotEmpty) {
          lastVideoPath = mediaPath;
        }
      }
      final attachmentError = ChatAttachmentEvidence.unavailableReason(
        attachments,
        allowRemoteMultimodal: apiProviderSelected || remoteCfg.usesCloudApi,
        allowVideo: videoEditTurn,
      );
      if (attachmentError != null) {
        listener.onTurnError(attachmentError);
        return;
      }
      final slashMsg = await ChatSlashCommandRouter.tryHandle(
        text: text, ref: ref,
        engineOnline: engineOnline || remoteCfg.isRemote, activeModel: effectiveModel,
      );
      if (slashMsg != null) {
        await _emitRoutedMessage(
          message: slashMsg, generationId: generationId, isMounted: isMounted, listener: listener,
        );
        return;
      }
      final sw = Stopwatch()..start();
      final routeRes = await turnRouter.tryRoute(
        text: text, coordinator: coordinator,
        engineOnline: engineOnline || remoteCfg.isRemote,
        activeModelPath: effectiveModelPath, lastLinuxFilePath: lastLinuxFilePath,
        lastVideoPath: lastVideoPath,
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
        if (remoteCfg.usesAntigravityCli) {
          final fullPrompt = _promptWithAttachments(text, attachments);
          final bridge = AgyBridgeServer.instance;
          if (bridge.hasEngine) {
            try {
              final ans = await bridge.generateDirect(fullPrompt);
              if (ans.trim().isNotEmpty) {
                await _emitRoutedMessage(
                  message: ChatMessage(
                    id: DateTime.now().microsecondsSinceEpoch.toString(),
                    sender: MessageSender.ai, text: ans,
                    timestamp: DateTime.now(), status: MessageStatus.sent,
                  ),
                  generationId: generationId, isMounted: isMounted, listener: listener,
                );
                return;
              }
            } catch (_) {}
          }
          await _webAiFallback.handleFallback(
            gateway: ref.read(browserAiGatewayProvider), text: fullPrompt,
            listener: listener, generationId: generationId,
            isMounted: isMounted, streamSession: streamSession,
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
