part of '../../../core/providers/chat_provider.dart';

// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

/// Vincula la sesión de voz con las respuestas del Chat.
extension ChatNotifierVoice on ChatNotifier {
  Future<void> speakLastResponse() async {
    if (_lastAiMessage()?.text case final text? when text.isNotEmpty) {
      await _voiceCoordinator.speakText(text);
    }
  }

  Future<void> speakMessage(String text) =>
      _voiceCoordinator.speakMessageNow(text);

  ChatMessage? _lastAiMessage() {
    for (final message in state.messages.reversed) {
      if (message.sender == MessageSender.ai) return message;
    }
    return null;
  }

  Future<bool> startVoiceConversation() =>
      _voiceCoordinator.startVoiceConversation(
        onTranscriptReady: (text) async {
          if (!mounted || state.generating) return null;
          final intercepted = await ChatVoiceActionInterceptor.tryHandle(
            text,
            onStatus: (status) => liveVoiceStatusText.value = status,
          );
          if (intercepted != null) {
            if (!mounted) return null;
            final now = DateTime.now();
            onMessageAppended(
              ChatMessage(
                id: '${now.microsecondsSinceEpoch}_u',
                sender: MessageSender.user,
                text: text,
                timestamp: now,
                status: MessageStatus.sent,
                source: MessageSource.model,
              ),
            );
            onMessageAppended(
              ChatMessage(
                id: '${now.microsecondsSinceEpoch}_a',
                sender: MessageSender.ai,
                text: intercepted,
                timestamp: DateTime.now(),
                status: MessageStatus.sent,
                source: MessageSource.model,
              ),
            );
            return intercepted;
          }
          final previous = _lastAiMessage()?.id;
          await send(text);
          if (!mounted || state.pendingTool != null) return null;
          final answer = _lastAiMessage();
          return answer != null &&
                  answer.id != previous &&
                  answer.status != MessageStatus.error
              ? answer.text
              : null;
        },
        isMounted: () => mounted,
        onLiveTranscript: (text, {required isUser}) {
          if (!mounted) return;
          onMessageAppended(
            ChatMessage(
              id: DateTime.now().microsecondsSinceEpoch.toString(),
              sender: isUser ? MessageSender.user : MessageSender.ai,
              text: text,
              timestamp: DateTime.now(),
              status: MessageStatus.sent,
              source: MessageSource.model,
            ),
          );
        },
      );

  ValueNotifier<double> get liveVoiceAudioLevel => _voiceCoordinator.liveAudioLevel;
  ValueNotifier<String> get liveVoiceStatusText => _voiceCoordinator.liveStatusText;

  void stopVoiceConversation() => _voiceCoordinator.stopVoiceConversation();
}
