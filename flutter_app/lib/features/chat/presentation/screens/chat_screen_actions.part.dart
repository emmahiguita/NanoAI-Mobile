part of 'chat_screen.dart';

/// Controles superiores de la cabecera del Chat con botones uniformes de 38 dp:
/// `[←] [≡] [Modelo ▼]` a izquierda/centro y `[Audio] [Nuevo chat]` a la derecha.
extension _ChatScreenActions on _ChatScreenState {
  Widget _headerIconBtn({
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
    Color? color,
    double iconSize = 18.5,
  }) => Semantics(
    button: true,
    label: tooltip,
    child: IconButton(
      tooltip: tooltip,
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: const Size(38, 38),
        fixedSize: const Size(38, 38),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
      icon: Icon(icon, size: iconSize, color: color),
      onPressed: onPressed,
    ),
  );

  /// Muestra directamente la píldora flexible del modelo activo sin iconos duplicados.
  Widget _chatHeaderCenter() => const Align(
    alignment: Alignment.centerLeft,
    child: ChatModelSelectorPill(),
  );

  /// Agrupa controles rápidos superiores (Audio TTS, Nuevo chat y Terminal en desktop).
  Widget _chatActions(
    ChatState state,
    ChatNotifier notifier, {
    required bool voiceEnabled,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _headerIconBtn(
          tooltip: voiceEnabled ? 'Desactivar audio de voz' : 'Activar audio de voz',
          icon: voiceEnabled
              ? CupertinoIcons.speaker_2_fill
              : CupertinoIcons.speaker_slash,
          color: voiceEnabled ? scheme.primary : scheme.onSurfaceVariant,
          onPressed: () async {
            HapticFeedback.selectionClick();
            final next = !voiceEnabled;
            await ref.read(settingsProvider.notifier).setVoiceEnabled(next);
            if (mounted) {
              _showHonestError(
                next
                    ? 'Audio activado · Nano leerá sus respuestas en voz alta'
                    : 'Audio desactivado · Solo texto (silenciado)',
              );
            }
          },
        ),
        _headerIconBtn(
          tooltip: 'Nueva conversación',
          icon: CupertinoIcons.square_pencil,
          onPressed: state.generating || state.messages.isEmpty
              ? null
              : () => _startNewConversation(notifier),
        ),
        if (MediaQuery.sizeOf(context).width >= 960)
          _headerIconBtn(
            tooltip: _desktopTerminalOpen
                ? 'Ocultar terminal integrada'
                : 'Abrir terminal integrada',
            icon: CupertinoIcons.chevron_left_slash_chevron_right,
            iconSize: 17.5,
            color: _desktopTerminalOpen
                ? scheme.primary
                : scheme.onSurfaceVariant,
            onPressed: () => setState(
              () => _desktopTerminalOpen = !_desktopTerminalOpen,
            ),
          ),
      ],
    );
  }
}
