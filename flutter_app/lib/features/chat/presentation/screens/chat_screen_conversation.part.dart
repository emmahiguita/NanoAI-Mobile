part of 'chat_screen.dart';

extension _ChatScreenConversation on _ChatScreenState {
  void _showHonestError(String message) {
    if (!mounted) return;
    final colors = Theme.of(context).extension<NanoThemeExtension>()!.colors;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: colors.surfaceVariant,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  /// Captura dictado profesional corto o de párrafo completo sin perder lo hablado al detener.
  ///
  /// QUÉ HACE:
  /// Si `_listening` está activo y el usuario pulsa Detener, invoca `finishVoiceRecognition()`
  /// para cerrar el micrófono y transcribir todo el audio capturado (en lugar de cancelarlo).
  Future<void> _toggleMic() async {
    if (!_listening && _conversationActive) await _toggleConversation();
    if (!mounted) return;
    final notifier = ref.read(chatProvider.notifier);

    if (_listening) {
      notifier.liveVoiceStatusText.value = 'Transcribiendo tu dictado…';
      notifier.liveVoiceAudioLevel.value = 0.0;
      await NanoRuntimeApi.instance.finishVoiceRecognition();
      return;
    }

    final epoch = ++_dictationEpoch;
    final draft = _textController.text;
    String lastApplied = draft;
    _dictatedText = '';

    void apply(String speech) {
      final clean = speech.trim();
      if (!mounted || epoch != _dictationEpoch || clean.isEmpty) return;
      _dictatedText = clean;
      if (_textController.text != lastApplied) return;
      final merged = draft.isEmpty ? clean : '${draft.trimRight()} $clean';
      lastApplied = merged;
      _textController.value = TextEditingValue(
        text: merged,
        selection: TextSelection.collapsed(offset: merged.length),
      );
    }

    setState(() => _listening = true);
    NanoFloatingWrapper.activeController?.setListening(true);
    notifier.liveVoiceStatusText.value =
        'Escuchando… toca Detener cuando termines';

    final partialSub = NanoRuntimeApi.instance.voicePartialStream.listen(apply);
    final rmsSub = NanoRuntimeApi.instance.voiceRmsStream.listen((rms) {
      if (mounted && epoch == _dictationEpoch) {
        notifier.liveVoiceAudioLevel.value = rms;
      }
    });
    _partialSub = partialSub;

    try {
      final contacts = VoiceActionOrchestrator.shared.cachedContactNames;
      final hints = VoiceTranscriptRescorer.buildBiasingHints(
        contactNames: contacts,
      );
      final text = await NanoHybridSttService.instance.captureAndTranscribe(
        manualDictation: true,
        biasingHints: hints,
        knownContacts: contacts,
        onStatus: (status) {
          if (mounted && epoch == _dictationEpoch) {
            notifier.liveVoiceStatusText.value = status;
          }
        },
      );
      if (!mounted || epoch != _dictationEpoch) return;
      if (text != null && text.trim().isNotEmpty) {
        apply(text);
      }
      if (_dictatedText.isEmpty) {
        _showHonestError(
          'No se detectó voz clara. Acércate al micrófono e inténtalo de nuevo.',
        );
      }
    } finally {
      await partialSub.cancel();
      await rmsSub.cancel();
      if (epoch == _dictationEpoch) {
        _partialSub = null;
        notifier.liveVoiceAudioLevel.value = 0.0;
        notifier.liveVoiceStatusText.value = '';
        if (mounted) setState(() => _listening = false);
        NanoFloatingWrapper.activeController?.setListening(false);
      }
    }
  }

  /// Activa o detiene la conversación continua por voz (Gemini Live o bucle por turnos).
  Future<void> _toggleConversation() async {
    final notifier = ref.read(chatProvider.notifier);
    if (notifier.isVoiceConversationActive) {
      notifier.stopVoiceConversation();
      if (mounted) setState(() => _conversationActive = false);
      return;
    }
    if (_listening) return;
    notifier.liveVoiceStatusText.value = 'Iniciando voz…';
    setState(() => _conversationActive = true);
    final completed = await notifier.startVoiceConversation();
    if (mounted) setState(() => _conversationActive = false);
    if (!completed && mounted) {
      _showHonestError(
        'No se pudo escuchar nada. Verifica el micrófono y la conexión.',
      );
    }
  }

  /// Desplaza al final tras insertar un mensaje o recuperar el historial.
  void _scrollToBottom({bool forceJump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isReadingMode || !_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if (forceJump || MediaQuery.disableAnimationsOf(context)) {
        _scrollController.jumpTo(target);
      } else {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// Sigue los fragmentos solo si el usuario ya está cerca de la respuesta.
  void _followStreamingResponse() {
    if (_isReadingMode ||
        _streamScrollScheduled ||
        !_scrollController.hasClients ||
        _scrollController.position.extentAfter > NanoSpacing.xxxl) {
      return;
    }
    _streamScrollScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _streamScrollScheduled = false;
      if (!mounted || _isReadingMode || !_scrollController.hasClients) return;
      final position = _scrollController.position;
      if (!position.isScrollingNotifier.value) {
        position.jumpTo(position.maxScrollExtent);
      }
    });
  }

  /// Inicia una nueva sesión limpia archivando la anterior en el historial soberano.
  Future<void> _startNewConversation(ChatNotifier notifier) async {
    final state = ref.read(chatProvider);
    if (state.messages.isEmpty) return;
    HapticFeedback.selectionClick();
    await ChatHistoryStore().archiveConversation(state.messages);
    await notifier.clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Nueva conversación iniciada · Chat anterior guardado en historial',
          ),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }
}
