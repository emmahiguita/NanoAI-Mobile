part of 'chat_send_use_case.dart';

/// Recupera el catálogo real de herramientas MCP con timeout acotado.
Future<String> _discoverMcpContext(Ref ref, String query) async {
  try {
    final snapshot = await ref
        .read(mcpConnectionRegistryProvider)
        .ensureToolsDiscovered()
        .timeout(const Duration(seconds: 18));
    return ChatMcpToolContext.build(snapshot, query: query);
  } on Object {
    return 'Catálogo MCP no disponible ahora; no inventes nombres de tools.';
  }
}

/// Recupera las skills instaladas relevantes para [query] sin fallar el turno.
Future<String> _loadSkillContext(Ref ref, String query) async {
  try {
    return await ref.read(promptSkillStoreProvider).contextFor(query);
  } on Object {
    return '';
  }
}

extension ChatSendResumeX on ChatSendUseCase {
  /// Emite una respuesta enrutada con animación de escritura progresiva antes de fijarla.
  Future<void> _emitRoutedMessage({
    required ChatMessage message,
    required int generationId,
    required bool Function() isMounted,
    required ChatActionListener listener,
  }) async {
    final displayText = message.text
        .replaceAll(RegExp(r'\[NANO_IMAGE:[^\]]+\]'), '')
        .trim();
    final completed = await ChatProgressiveReveal.streamText(
      fullText: displayText.isEmpty ? message.text : displayText,
      generationId: generationId,
      isMounted: isMounted,
      streamSession: streamSession,
      listener: listener,
    );
    if (completed) listener.onMessageAppended(message);
  }

  String _promptWithAttachments(String text, List<ChatAttachment> attachments) {
    if (attachments.isEmpty) return text;
    final attachmentContext = attachments
        .map((a) => '--- ${a.name} (${a.kind.name}) ---\n${a.content.trim()}')
        .join('\n\n');
    return '$text\n\nContenido de adjuntos:\n$attachmentContext';
  }

  /// Continúa el proceso de generación recurrente hacia el motor activo
  /// (Local LiteRT/GGUF/MNN, Antigravity CLI `agy`, API Cloud o Servidor PC).
  Future<void> resumeInference({
    required String text,
    required List<String> trace,
    required List<ChatAttachment> attachments,
    required int generationId,
    required String activeModel,
    required String sessionId,
    required bool Function() isMounted,
    required List<ChatMessage> Function() getMessages,
    required ChatActionListener listener,
  }) async {
    final settings = ref.read(settingsProvider);
    final engine = ref.read(runtimeEngineProvider.notifier);
    await inferenceCoordinator.generateRound(
      text: text,
      toolTrace: trace,
      attachments: attachments,
      generationId: generationId,
      activeModel: activeModel,
      sessionId: sessionId,
      temperature: settings.temperature,
      topP: settings.topP,
      maxTokens: settings.maxTokens < 32 ? 32 : settings.maxTokens,
      getEnginePhase: () => engine.phase,
      getEngineLive: () => engine.isLive,
      isMounted: isMounted,
      getMessages: getMessages,
      onToolTraceAppended: listener.onToolTraceAppended,
      onToolPaused: listener.onToolPaused,
      onStreamingText: listener.onStreamingText,
      onSuccess: listener.onInferenceSuccess,
      onError: listener.onTurnError,
      onEngineError:
          ({required errorText, required degraded, required engineOnline}) =>
              listener.onEngineError(
                errorText: errorText,
                degraded: degraded,
                engineOnline: engineOnline,
              ),
    );
  }

  Future<void> approvePending({
    required String activeModel,
    required String sessionId,
    required bool Function() isMounted,
    required List<ChatMessage> Function() getMessages,
    required ChatActionListener listener,
    required void Function() onSetGenerating,
  }) => _approvalUseCase.approve(
    activeModel: activeModel,
    sessionId: sessionId,
    isMounted: isMounted,
    getMessages: getMessages,
    listener: listener,
    onSetGenerating: onSetGenerating,
  );

  Future<void> rejectPending({
    required String? pendingTool,
    required String activeModel,
    required String sessionId,
    required bool Function() isMounted,
    required List<ChatMessage> Function() getMessages,
    required ChatActionListener listener,
    required void Function() onSetGenerating,
  }) => _approvalUseCase.reject(
    pendingTool: pendingTool,
    activeModel: activeModel,
    sessionId: sessionId,
    isMounted: isMounted,
    getMessages: getMessages,
    listener: listener,
    onSetGenerating: onSetGenerating,
  );
}
