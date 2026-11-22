part of 'chat_screen.dart';

/// Comparte el cuerpo de mensajes y el compositor entre la vista vertical y horizontal.
///
/// Calcula el ancho disponible (`maxWidth: 880`) y delega la cabecera y controles
/// exclusivamente a la barra superior de `NanoScreenShell`, mostrando los chips de
/// sugerencia únicamente en la última respuesta completada del asistente.
extension _ChatScreenViewport on _ChatScreenState {
  Widget _buildChatViewport(
    ChatState state,
    ChatNotifier notifier,
    NanoColors colors,
    ApiProviderConnection? cloud,
  ) {
    return SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = NanoBreakpoints.isShort(constraints.maxHeight);
          final width = constraints.maxWidth;
          final maxWidth = width <= NanoBreakpoints.compactMax ? width : 880.0;
          const horizontalPadding = NanoSpacing.lg;
          final chatBody = Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: _messageList(
                state,
                notifier,
                bottomPadding: 8,
                emptyBottomPadding: 16,
                sidePadding: horizontalPadding,
                cloud: cloud,
              ),
            ),
          );
          return NanoViewportColumn(
            body: chatBody,
            footer: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: _buildComposerBar(
                  context,
                  state,
                  notifier,
                  colors,
                  compact: compact,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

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
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        sidePadding,
        topPadding,
        sidePadding,
        bottomPadding,
      ),
      itemCount: state.messages.length + (state.generating ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == state.messages.length) {
          return StreamingBubble(text: state.streamingText);
        }

        final message = state.messages[index];
        final isUser = message.sender == MessageSender.user;
        final isError = message.status == MessageStatus.error;
        final isLatestAssistant = !isUser && index == state.messages.length - 1;

        return AnimatedMessageEntry(
          key: ValueKey(message.id),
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
        );
      },
    );
  }
}
