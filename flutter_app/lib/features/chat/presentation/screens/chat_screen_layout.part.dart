part of 'chat_screen.dart';

extension _ChatScreenLayout on _ChatScreenState {
  /// Vuelve del cuerpo alternativo antes de abandonar la pantalla.
  void _handleBack(BuildContext context) {
    if (_isReadingMode) {
      setState(() => _isReadingMode = false);
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go('/dashboard');
    }
  }

  /// Muestra en ambos diseños la API que resuelve los turnos del chat.
  Widget _buildChatScreen(BuildContext context) {
    final colors = Theme.of(context).extension<NanoThemeExtension>()!.colors;
    final state = ref.watch(chatProvider);
    final notifier = ref.read(chatProvider.notifier);
    final connection = ref.watch(apiChatConnectionProvider).valueOrNull;
    final cloud = connection?.config.provider == ApiProviderKind.local
        ? null
        : connection;

    ref.listen(chatProvider.select((s) => s.messages.length), (
      previous,
      current,
    ) {
      final message = ref.read(chatProvider).messages.lastOrNull;
      if (previous != null &&
          current > previous &&
          message?.sender == MessageSender.user) {
        _scrollToBottom();
      } else {
        _followStreamingResponse();
      }
    });
    ref.listen(chatProvider.select((s) => s.generating), (prev, next) {
      if (prev == true && !next) {
        final last = ref.read(chatProvider).messages.lastOrNull;
        if (last != null && last.sender == MessageSender.ai) {
          _streamedMessageId = last.id;
        }
      }
      _followStreamingResponse();
      NanoFloatingWrapper.activeController?.setActivity(
        next ? NanoActivity.thinking : NanoActivity.idle,
      );
    });
    ref.listen(chatProvider.select((s) => s.streamingText), (_, __) {
      _followStreamingResponse();
    });
    ref.listen(chatProvider.select((s) => s.pendingTool), (prev, next) {
      if (next != null && prev != next) _showToolConfirmDialog(next);
    });

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBack(context);
        }
      },
      child: _buildChatShell(context, state, notifier, colors, cloud),
    );
  }

  /// La ruta independiente usa solo los márgenes del sistema y del teclado.
  Widget _buildChatShell(
    BuildContext context,
    ChatState state,
    ChatNotifier notifier,
    NanoColors colors,
    ApiProviderConnection? cloud,
  ) {
    return NanoScreenShell(
      scaffoldKey: _scaffoldKey,
      title: '',
      drawerInHeader: true,
      showBack: true,
      onBack: () => _handleBack(context),
      backgroundColor: colors.backgroundPrimary,
      hideHeader: _isReadingMode,
      resizeToAvoidBottomInset: true,
      headerCenter: _isReadingMode ? null : _chatHeaderCenter(),
      onDrawerChanged: (isOpen) =>
          ref.read(nanoLocalDrawerOpenProvider.notifier).state = isOpen,
      drawer: _isReadingMode
          ? null
          : ChatGptDrawer(
              onNewChat: () => _startNewConversation(notifier),
              onRestoreConversation: (restored) async {
                final current = ref.read(chatProvider).messages;
                if (current.isNotEmpty) {
                  await ChatHistoryStore().archiveConversation(current);
                }
                await notifier.loadConversation(restored);
              },
              onOpenReadingMode: () => setState(() => _isReadingMode = true),
              onExportPdf: () => _exportFullChatPdf(ref.read(chatProvider)),
              onExportMarkdown: () =>
                  _exportFullChatMarkdown(ref.read(chatProvider)),
              onClearChat: () => _showClearDialog(notifier),
            ),
      trailing: _isReadingMode ? null : _chatActions(state, notifier),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // La lectura ocupa el plano superior sin desmontar la consola.
          Offstage(
            offstage: _isReadingMode,
            child: ExcludeFocus(
              excluding: _isReadingMode,
              child: TickerMode(
                enabled: !_isReadingMode,
                child: _buildChatViewport(state, notifier, colors, cloud),
              ),
            ),
          ),
          if (_isReadingMode)
            Positioned.fill(
              child: _ReadingMode(
                messages: state.messages,
                model: state.activeModel,
                onExit: () => setState(() => _isReadingMode = false),
              ),
            ),
        ],
      ),
    );
  }
}
