part of 'chat_screen.dart';

/// Renderizado virtualizado del historial del Chat y burbuja reactiva de streaming.
///
/// QUÉ HACE:
/// Construye la lista de mensajes (`ListView.builder`) compartida entre vista móvil
/// y panel dividido PC, manteniendo aislada la actualización por token en `_LiveStreamingBubble`.
///
/// POR QUÉ EXISTE:
/// Separa la virtualización del listado respecto al viewport responsivo Chat+Terminal
/// para mantener ambos archivos por debajo de 199 líneas físicas (SRP).
extension _ChatScreenMessageList on _ChatScreenState {
  /// Lista virtualizada de mensajes compartida entre modo vertical y horizontal.
  Widget _messageList(
    ChatState state,
    ChatNotifier notifier, {
    required double bottomPadding,
    required double emptyBottomPadding,
    required double sidePadding,
    ApiProviderConnection? cloud,
    double topPadding = 8,
  }) {
    if (state.messages.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(bottom: emptyBottomPadding),
        child: EmptyChat(
          engineOnline: state.engineOnline,
          hasModel: state.activeModelPath != null,
          cloudProvider: cloud?.config.provider.label,
          onSuggestion: notifier.send,
          onRetry: notifier.refreshEngine,
          onGoModels: () => context.go('/models'),
        ),
      );
    }
    return ListView.builder(
      controller: _scrollController,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: Theme.of(context).platform == TargetPlatform.windows
          ? const ChatDesktopScrollPhysics()
          : const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        sidePadding,
        topPadding,
        sidePadding,
        bottomPadding,
      ),
      itemCount: state.messages.length + (state.generating ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == state.messages.length) {
          return const RepaintBoundary(child: _LiveStreamingBubble());
        }

        final message = state.messages[index];
        final isUser = message.sender == MessageSender.user;
        final isError = message.status == MessageStatus.error;
        final isLatestAssistant = !isUser && index == state.messages.length - 1;

        return RepaintBoundary(
          key: ValueKey(message.id),
          child: AnimatedMessageEntry(
            isUser: isUser,
            animate: message.id != _streamedMessageId,
            child: GestureDetector(
              onLongPress: state.generating
                  ? null
                  : () => _showDeleteDialog(notifier, message),
              child: MessageBubble(
                text: message.text,
                isUser: isUser,
                model: cloud?.config.model ?? state.activeModel,
                timestamp: message.timestamp,
                isError: isError,
                source: message.source,
                attachmentNames: message.attachmentNames,
                suggestions: isLatestAssistant && !state.generating
                    ? message.suggestions
                    : const [],
                onRetry: !isUser && !state.generating
                    ? () => notifier.retry(message.id)
                    : null,
                onDelete: state.generating
                    ? null
                    : () => _showDeleteDialog(notifier, message),
                onSuggestionSelected: state.generating
                    ? null
                    : (sug) => notifier.send(sug),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Hoja reactiva que observa únicamente `streamingText` para evitar
/// reconstruir todo el listado de historial en cada flush del stream.
class _LiveStreamingBubble extends ConsumerWidget {
  const _LiveStreamingBubble();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = ref.watch(chatProvider.select((s) => s.streamingText));
    return StreamingBubble(text: text);
  }
}
