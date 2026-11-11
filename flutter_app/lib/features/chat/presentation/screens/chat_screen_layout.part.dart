part of 'chat_screen.dart';

extension _ChatScreenLayout on _ChatScreenState {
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = ref.watch(chatProvider);
    final notifier = ref.read(chatProvider.notifier);
    final connection = ref.watch(apiChatConnectionProvider).valueOrNull;
    final cloud = connection?.config.provider == ApiProviderKind.local
        ? null
        : connection;

    ref.listen(
      chatProvider.select((s) => s.messages.length),
      (_, __) => _scrollToBottom(),
    );
    ref.listen(chatProvider.select((s) => s.generating), (_, next) {
      _scrollToBottom();
      NanoFloatingWrapper.activeController?.setActivity(
        next ? NanoActivity.thinking : NanoActivity.idle,
      );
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
      child: NanoShellBarScope(
        child: _buildChatShell(context, state, notifier, colors, isDark, cloud),
      ),
    );
  }

  /// Comparte el área segura del dock con el historial y el compositor.
  Widget _buildChatShell(
    BuildContext context,
    ChatState state,
    ChatNotifier notifier,
    NanoColors colors,
    bool isDark,
    ApiProviderConnection? cloud,
  ) {
    return NanoScreenShell(
      title: 'Chat',
      showBack: true,
      onBack: () => _handleBack(context),
      backgroundColor: colors.backgroundPrimary,
      hideHeader: _isReadingMode,
      resizeToAvoidBottomInset: true,
      drawerInHeader: true,
      trailing: _isReadingMode ? null : _chatActions(state, notifier, colors),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Z0/Z1 Fondo Espacial con Iluminación Subsuperficial Cyan/Navy
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    colors.backgroundPrimary,
                    colors.backgroundSecondary,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: -80,
            right: -40,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    colors.accentSky.withValues(alpha: isDark ? 0.12 : 0.07),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // 2. Contenido del Chat / Modo Lectura / Modo Landscape
          Positioned.fill(
            child: _isReadingMode
                ? _ReadingMode(
                    messages: state.messages,
                    model: state.activeModel,
                    onExit: () => setState(() => _isReadingMode = false),
                  )
                : _buildChatViewport(state, notifier, colors, cloud),
          ),
        ],
      ),
    );
  }
}
