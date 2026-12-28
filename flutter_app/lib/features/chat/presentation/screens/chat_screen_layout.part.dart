part of 'chat_screen.dart';

extension _ChatScreenLayout on _ChatScreenState {
  /// Sale de lectura, terminal embebida en móvil o regresa a la ruta previa / Inicio.
  void _handleBack(BuildContext context) {
    if (_isReadingMode) {
      setState(() => _isReadingMode = false);
      return;
    }
    if (_terminalOpen && MediaQuery.sizeOf(context).width < 960) {
      _closeTerminal();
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
  /// Excluye `streamingText` de este watch para aislar los rebuilds por token.
  Widget _buildChatScreen(BuildContext context) {
    final colors = Theme.of(context).extension<NanoThemeExtension>()!.colors;
    ref.watch(
      chatProvider.select(
        (s) => (
          s.messages,
          s.generating,
          s.activeModel,
          s.activeModelPath,
          s.engineOnline,
          s.attachments,
        ),
      ),
    );
    final state = ref.read(chatProvider);
    final notifier = ref.read(chatProvider.notifier);
    final voiceEnabled = ref.watch(settingsProvider.select((s) => s.voiceEnabled));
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
        if (last != null &&
            last.sender == MessageSender.ai &&
            last.status != MessageStatus.error) {
          _streamedMessageId = last.id;
          if (ref.read(settingsProvider).voiceEnabled && !_conversationActive) {
            unawaited(notifier.speakLastResponse());
          }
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
        child: _buildChatShell(
          context,
          state,
          notifier,
          colors,
          cloud,
          voiceEnabled: voiceEnabled,
        ),
    );
  }

  /// Construye el panel lateral unificado de Chat para el drawer global de Nano.
  Widget _buildChatContextualDrawer(
    BuildContext drawerContext,
    VoidCallback closeDrawer,
  ) {
    final notifier = ref.read(chatProvider.notifier);
    return ChatGptDrawer(
      onCloseDrawer: closeDrawer,
      onRestoreConversation: (restored) async {
        final current = ref.read(chatProvider).messages;
        if (current.isNotEmpty) {
          await ChatHistoryStore().archiveConversation(current);
        }
        await notifier.loadConversation(restored);
      },
      onOpenReadingMode: () {
        if (mounted) setState(() => _isReadingMode = true);
      },
      terminalOpen: _terminalOpen,
      onToggleTerminal: _toggleTerminal,
      onExportPdf: () => _exportFullChatPdf(ref.read(chatProvider)),
      onExportMarkdown: () => _exportFullChatMarkdown(ref.read(chatProvider)),
      onClearChat: () => _showClearDialog(notifier),
      onNewChat: () => _startNewConversation(notifier),
      showModelOptions:
          MediaQuery.sizeOf(drawerContext).width <
          NanoBreakpoints.desktopModelsPanelMinWidth,
    );
  }

  /// La ruta independiente delega el menú único al búho/FAB global de Nano.
  Widget _buildChatShell(
    BuildContext context,
    ChatState state,
    ChatNotifier notifier,
    NanoColors colors,
    ApiProviderConnection? cloud, {
    required bool voiceEnabled,
  }) {
    final hideMobileTerminalHeader =
        _terminalOpen && MediaQuery.sizeOf(context).width < 960;
    final hideShellHeader = _isReadingMode || hideMobileTerminalHeader;
    return NanoScreenShell(
      title: '',
      // Usa el búho/FAB oficial de Nano en cabecera sin botón atrás ni drawer duplicado.
      drawerInHeader: true,
      alwaysShowDrawer: true,
      showBack: false,
      onBack: () => _handleBack(context),
      headerPadding: const EdgeInsets.fromLTRB(6, 2, 6, 2),
      backgroundColor: colors.backgroundPrimary,
      hideHeader: hideShellHeader,
      resizeToAvoidBottomInset: true,
      headerCenter: hideShellHeader ? null : _chatHeaderCenter(),
      trailing: hideShellHeader
          ? null
          : _chatActions(state, notifier, voiceEnabled: voiceEnabled),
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
