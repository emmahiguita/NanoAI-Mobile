part of 'nano_nav_search_panel.dart';

/// Ensambla una sola entrada; el estado conserva voz, foco y controladores.
extension _NanoNavSearchPanelView on _NanoNavSearchPanelState {
  void _showDictationNotice(String msg) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
  }

  /// Activa o detiene la conversación por voz del ámbito actual o abre Chat en modo voz.
  void _voiceConversationAction() {
    final handler = widget.inputConfig?.onVoiceConversation;
    if (handler != null) {
      handler();
      return;
    }
    ref.read(settingsProvider.notifier).setVoiceEnabled(true);
    GoRouter.of(context).push('/chat?voice=1');
  }

  Widget buildEditor(BuildContext context) => AnimatedSize(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180),
    curve: Curves.easeOutCubic,
    alignment: Alignment.bottomCenter,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.inputConfig?.toolContext != null ||
            widget.inputConfig?.toolControls != null)
          NanoInputContextBar(
            tool: widget.inputConfig?.toolContext,
            controls: widget.inputConfig?.toolControls,
          ),
        NanoNavSearchInputRow(
          brightness: widget.brightness,
          controller: _controller,
          focusNode: _focusNode,
          hint: _dictating
              ? '🎙️ Escuchando… habla ahora'
              : (widget.inputConfig?.hint ?? widget.searchHint),
          hasText: _hasText,
          onAttach: widget.inputConfig?.onAttach,
          onSubmitted: _submit,
          onClear: _controller.clear,
          onVoice: _voiceAction,
          onVoiceConversation: _voiceConversationAction,
          voiceConversationActive:
              widget.inputConfig?.isVoiceConversationActive ?? false,
          listening: (widget.inputConfig?.isListening ?? false) || _dictating,
          compact: widget.compact,
          processing: widget.inputConfig?.isGenerating ?? false,
          onStop: widget.inputConfig?.onStop,
          toolControls: widget.inputConfig?.toolControls,
          submitLabel: widget.inputConfig?.submitLabel ?? 'Enviar',
        ),
      ],
    ),
  );
}
