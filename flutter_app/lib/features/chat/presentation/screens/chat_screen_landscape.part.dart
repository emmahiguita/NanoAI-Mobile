part of 'chat_screen.dart';

/// Comparte el cuerpo de mensajes y el compositor entre la vista vertical y horizontal.
///
/// Calcula el ancho disponible, activa el dock con el breakpoint compartido y delega la cabecera a `NanoScreenShell`.
/// Muestra los chips de
/// sugerencia únicamente en la última respuesta completada del asistente.
extension _ChatScreenViewport on _ChatScreenState {
  /// Mantiene el historial y el editor montados mientras cambia el ancho del terminal.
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
          final showTerminalSplit = width >= 960 && _desktopTerminalOpen;
          final chatColumnWidth = showTerminalSplit ? width * 0.55 : width;
          // Da más ancho a respuestas y compositor en escritorio sin estirar ultrawide.
          final maxWidth = chatColumnWidth <= NanoBreakpoints.compactMax
              ? chatColumnWidth
              : chatColumnWidth.clamp(0.0, 1040.0).toDouble();
          final horizontalPadding = showTerminalSplit
              ? 14.0
              : (width < 600 ? 12.0 : 16.0);
          final dividerColor = colors.outlineVariant.withValues(alpha: 0.16);
          final chatBody = Column(
            children: [
              Divider(height: 1, thickness: 0.7, color: dividerColor),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: _messageList(
                      state,
                      notifier,
                      bottomPadding: 6,
                      emptyBottomPadding: 8,
                      sidePadding: horizontalPadding,
                      topPadding: 8,
                      cloud: cloud,
                    ),
                  ),
                ),
              ),
            ],
          );
          final chatColumn = NanoViewportColumn(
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
          final reduced = MediaQuery.disableAnimationsOf(context);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: chatColumn),
              AnimatedSize(
                alignment: Alignment.centerRight,
                duration: reduced || width < 960
                    ? Duration.zero
                    : NanoMotionDurations.emphasized,
                curve: NanoMotionCurves.emphasized,
                child: showTerminalSplit
                    ? SizedBox(
                        width: width * 0.45,
                        child: ChatDesktopTerminalPane(
                          onClose: () =>
                              setState(() => _desktopTerminalOpen = false),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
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
