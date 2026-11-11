part of 'chat_screen.dart';

/// Comparte historial y escritura entre la presentación normal y la compacta.
extension _ChatScreenViewport on _ChatScreenState {
  /// Usa el alto que deja la cabecera y el dock, incluidos los cambios por IME.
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
          final horizontalPadding = width < 400
              ? 6.0
              : (compact ? 8.0 : 10.0);
          return NanoViewportColumn(
            header: cloud != null
                ? ChatApiConnectionBadge(connection: cloud)
                : compact
                ? null
                : NanoActiveModelGlassCard(
                    modelName: state.activeModel,
                    isOnline: state.engineOnline,
                    isGenerating: state.generating,
                    tps: state.messages.lastOrNull?.tps,
                    onTap: () => context.go('/models'),
                  ),
            body: Center(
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
            ),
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

  /// QUÉ HACE: Lista virtualizada de mensajes compartida entre modo vertical y horizontal.
  /// CÓMO FUNCIONA: Renderiza burbujas de usuario, asistente, streaming en vivo o estado vacío (EmptyChat).
  /// POR QUÉ: Evita duplicación de código (DRY) y soporta sugerencias interactivas para responder sin escribir.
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
          onSuggestion: (text) {
            notifier.send(text);
          },
          onRetry: () => notifier.refreshEngine(),
          onGoModels: () => context.go('/models'),
        ),
      );
    }
    return ListView.builder(
      controller: _scrollController,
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
          return StreamingBubble(
            text: state.streamingText,
            model: cloud?.config.model ?? state.activeModel,
          );
        }

        final message = state.messages[index];
        final isUser = message.sender == MessageSender.user;
        final isError = message.status == MessageStatus.error;

        return AnimatedMessageEntry(
          key: ValueKey(message.id),
          isUser: isUser,
          child: GestureDetector(
            onLongPress: state.generating
                ? null
                : () => _showDeleteDialog(notifier, message),
            child: MessageBubble(
              text: message.text,
              isUser: isUser,
              model: state.activeModel,
              timestamp: message.timestamp,
              isError: isError,
              source: message.source,
              attachmentNames: message.attachmentNames,
              suggestions: message.suggestions,
              tps: message.tps,
              isLatest: index == state.messages.length - 1,
              onRetry: isError && !state.generating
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
