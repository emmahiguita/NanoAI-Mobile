part of '../../../core/providers/chat_provider.dart';

// Extensión de acciones de sesión, aprobación de herramientas y selección de modelo
// para ChatNotifier (< 199 líneas).
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

extension ChatNotifierActions on ChatNotifier {
  /// Refresca el estado de conexión con el motor de inferencia local.
  Future<void> refreshEngine() => _modelService.refreshEngine(
    activeModelPath: state.activeModelPath,
    isMounted: () => mounted,
    onEngineUpdated: ({required online, conn}) => state = state.copyWith(
      engineOnline: online,
      connection: conn ?? state.connection,
    ),
  );

  /// Aprueba la ejecución de la herramienta o plan actualmente en pausa.
  Future<void> approvePendingTool() => _sendUseCase.approvePending(
    activeModel: state.activeModel,
    sessionId: _modelService.sessionId,
    isMounted: () => mounted,
    getMessages: () => state.messages,
    listener: this,
    onSetGenerating: () => state = state.copyWith(
      generating: true,
      pendingTool: null,
      pendingToolDescription: null,
    ),
  );

  /// Rechaza la herramienta en pausa y notifica la cancelación al flujo.
  Future<void> rejectPendingTool() => _sendUseCase.rejectPending(
    pendingTool: state.pendingTool,
    activeModel: state.activeModel,
    sessionId: _modelService.sessionId,
    isMounted: () => mounted,
    getMessages: () => state.messages,
    listener: this,
    onSetGenerating: () => state = state.copyWith(
      generating: true,
      pendingTool: null,
      pendingToolDescription: null,
    ),
  );

  /// Detiene la generación en curso y persiste los mensajes actuales.
  Future<void> stop() async {
    await _sendUseCase.streamSession.stop(engine: _engine);
    state = state.copyWith(generating: false, streamingText: '');
    unawaited(_msgManager.persistMessages(state.messages));
  }

  /// Limpia la conversación actual, rota la clave de sesión y libera adjuntos temporales.
  Future<void> clear() async {
    if (state.generating) await stop();
    final attachments = state.attachments;
    await _deleteAttachmentMedia(attachments);
    _sendUseCase.coordinator.reset();
    _toolCoordinator.reset();
    _modelService.rotateSession(modelId: state.activeModel);
    state = state.copyWith(
      messages: const [],
      input: '',
      streamingText: '',
      attachments: const [],
      pendingTool: null,
      pendingToolDescription: null,
    );
    await _msgManager.clearAll();
  }

  /// Restaura una conversación archivada dentro del estado activo del chat.
  Future<void> loadConversation(List<ChatMessage> messages) async {
    if (state.generating) await stop();
    _sendUseCase.coordinator.reset();
    _toolCoordinator.reset();
    _modelService.rotateSession(modelId: state.activeModel);
    state = state.copyWith(
      messages: List<ChatMessage>.from(messages),
      input: '',
      streamingText: '',
      attachments: const [],
      pendingTool: null,
      pendingToolDescription: null,
    );
    await _msgManager.persistMessages(messages);
  }

  /// Elimina un mensaje individual por su identificador.
  void delete(String id) => state = state.copyWith(
    messages: _msgManager.deleteMessage(
      currentMessages: state.messages,
      id: id,
    ),
  );

  /// Reintenta el turno de usuario asociado a un mensaje de error.
  void retry(String errorMessageId) {
    if (state.generating) return;
    final result = _msgManager.retryMessage(
      currentMessages: state.messages,
      errorMessageId: errorMessageId,
    );
    if (result.userTextToRetry == null) return;
    state = state.copyWith(messages: result.messages);
    unawaited(
      send(
        result.userTextToRetry!,
      ).catchError((error) => debugPrint('[ChatNotifier] retry error: $error')),
    );
  }

  /// Selecciona y activa un modelo local con debounce y verificación de motor.
  void selectModel(
    String name, {
    String? path,
    bool confirmedExtreme = false,
  }) => _modelService.selectModel(
    name: name,
    path: path,
    confirmedExtreme: confirmedExtreme,
    currentModel: state.activeModel,
    currentModelPath: state.activeModelPath,
    onSelectionStarted: ({required selectedModel, required selectedPath}) =>
        state = state.copyWith(
          activeModel: selectedModel,
          activeModelPath: selectedPath,
          connection: ModelConnectionState.loadingModel,
          showModelSelector: false,
        ),
    onCheckEngine: (model, revision) =>
        _checkEngine(model: model, expectedRevision: revision),
  );
}
