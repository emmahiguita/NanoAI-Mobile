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

  /// Despacha la orden hablada a YouTube/Navegador/rutas de Nano o al slot activo.
  void _dispatchRecognizedVoice(String text) {
    final hasCustomSubmit =
        widget.inputConfig?.onSubmit != null || widget.onSearch != null;
    if (NanoNavVoiceDispatcher.tryDispatchCommand(
      context,
      text,
      ref: ref,
      requireNavVerbForRoutes: hasCustomSubmit,
    )) {
      if (widget.inputConfig?.clearOnSubmit ?? true) _controller.clear();
      if (!(widget.inputConfig?.keepFocusOnSubmit ?? false)) {
        _focusNode.unfocus();
      }
      return;
    }
    _submit(text);
  }

  /// Fallback universal del botón +: abre NanoAttachSheet e inyecta el comando elegido.
  Future<void> _defaultAttachAction() async {
    final selection = await NanoAttachSheet.show(context);
    if (selection == null || !mounted) return;
    if (selection.type == NanoAttachSelectionType.command &&
        selection.command != null) {
      final cmd = selection.command!;
      if (cmd == '@mapa') {
        await NanoSiataRadarSheet.show(context);
        return;
      }
      final current = _controller.text.trimRight();
      final next = current.isEmpty ? cmd : '$current $cmd';
      _controller.text = next;
      _controller.selection = TextSelection.collapsed(offset: next.length);
      if (!_focusNode.hasFocus) _focusNode.requestFocus();
      return;
    }
    if (selection.attachment case final picked?) {
      _showDictationNotice(
        'Adjunto "${picked.name}" listo; abre Chat para enviarlo.',
      );
    }
  }

  /// Activa la conversación por voz del ámbito actual o el asistente flotante sin ir a Chat.
  void _voiceConversationAction() {
    final handler = widget.inputConfig?.onVoiceConversation;
    if (handler != null) {
      handler();
      return;
    }
    ref.read(settingsProvider.notifier).setVoiceEnabled(true);
    if (NanoFloatingWrapper.expand()) {
      NanoFloatingWrapper.externalSession?.voice.startConversation();
      return;
    }
    _voiceAction();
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
          onAttach: widget.inputConfig?.onAttach ?? _defaultAttachAction,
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
