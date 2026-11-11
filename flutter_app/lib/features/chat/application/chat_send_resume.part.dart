part of 'chat_send_use_case.dart';

extension ChatSendResumeX on ChatSendUseCase {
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
      maxTokens: settings.maxTokens.clamp(32, 4096),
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
