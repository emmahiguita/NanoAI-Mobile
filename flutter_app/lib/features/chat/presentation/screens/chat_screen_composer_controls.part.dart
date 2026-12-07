part of 'chat_screen.dart';

extension _ChatScreenComposerControls on _ChatScreenState {
  /// Muestra la acción principal según el modo; en escritorio compacta voz a un único botón de dictado.
  Widget _composerControls(
    ChatState state,
    ChatNotifier notifier,
    NanoColors colors, {
    required bool hasText,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final platform = theme.platform;
    final isDesktop =
        platform == TargetPlatform.windows ||
        platform == TargetPlatform.linux ||
        platform == TargetPlatform.macOS;
    final canSend = hasText || state.attachments.isNotEmpty;
    final (icon, label, action, stopping) = switch ((
      _conversationActive,
      state.generating,
      canSend,
    )) {
      (true, _, _) => (
        CupertinoIcons.stop_fill,
        'Detener conversación por voz',
        _toggleConversation,
        true,
      ),
      (_, true, _) => (
        CupertinoIcons.stop_fill,
        'Detener respuesta',
        notifier.stop,
        true,
      ),
      (_, _, true) => (
        CupertinoIcons.arrow_up,
        'Enviar mensaje',
        () => _sendComposerMessage(notifier),
        false,
      ),
      _ when isDesktop => (
        _listening ? CupertinoIcons.stop_circle : CupertinoIcons.mic,
        _listening ? 'Detener dictado' : 'Dictar',
        _toggleMic,
        _listening,
      ),
      _ => (
        Icons.graphic_eq_rounded,
        'Conversar por voz',
        _toggleConversation,
        false,
      ),
    };

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // En móvil muestra dictado + voz en vivo; en escritorio evita duplicar botones de voz.
        if (!isDesktop &&
            !_conversationActive &&
            !state.generating &&
            (!hasText || _listening))
          _composerAction(
            icon: _listening ? CupertinoIcons.stop_circle : CupertinoIcons.mic,
            label: _listening ? 'Detener dictado' : 'Dictar',
            foreground: _listening ? colors.error : colors.onSurfaceVariant,
            onPressed: _toggleMic,
          ),
        AnimatedSwitcher(
          duration: NanoMotion.adapt(context, NanoMotionDurations.quick),
          switchInCurve: NanoMotionCurves.emphasized,
          switchOutCurve: NanoMotionCurves.standardAccel,
          transitionBuilder: (child, anim) => ScaleTransition(
            scale: Tween(begin: 0.86, end: 1.0).animate(anim),
            child: FadeTransition(opacity: anim, child: child),
          ),
          child: KeyedSubtree(
            key: ValueKey('${stopping}_${icon.codePoint}'),
            child: _composerAction(
              icon: icon,
              label: label,
              background: stopping ? scheme.error : scheme.primary,
              foreground: stopping ? scheme.onError : scheme.onPrimary,
              onPressed: !isDesktop && !canSend && _listening && !stopping
                  ? null
                  : action,
            ),
          ),
        ),
      ],
    );
  }

  /// Aplica el área táctil y micro-respuesta física de Nano a los controles del compositor.
  Widget _composerAction({
    required IconData icon,
    required String label,
    required Color foreground,
    required VoidCallback? onPressed,
    Color? background,
  }) => PressableScale(
    child: IconButton(
      tooltip: label,
      style: IconButton.styleFrom(
        foregroundColor: foreground,
        backgroundColor: background,
        minimumSize: const Size.square(NanoSpacing.minTouch),
        padding: const EdgeInsets.all(NanoSpacing.sm),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(icon, size: 19),
      onPressed: onPressed == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onPressed();
            },
    ),
  );
}
