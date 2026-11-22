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

  /// Añade parciales al borrador original. Detener invalida resultados tardíos.
  Future<void> _toggleMic() async {
    if (!_listening && _conversationActive) await _toggleConversation();
    if (!mounted) return;
    if (_listening) {
      ++_dictationEpoch;
      setState(() => _listening = false);
      NanoFloatingWrapper.activeController?.setListening(false);
      final subscription = _partialSub;
      _partialSub = null;
      await subscription?.cancel();
      await NanoRuntimeApi.instance.cancelVoiceRecognition();
      return;
    }

    final epoch = ++_dictationEpoch;
    final draft = _textController.text;
    String lastApplied = draft;
    _dictatedText = '';
    void apply(String speech) {
      if (!mounted || epoch != _dictationEpoch || speech.trim().isEmpty) return;
      _dictatedText = speech.trim();
      if (_textController.text != lastApplied) return;
      final text = draft.isEmpty
          ? speech.trim()
          : '${draft.trimRight()} ${speech.trim()}';
      lastApplied = text;
      _textController.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }

    setState(() => _listening = true);
    NanoFloatingWrapper.activeController?.setListening(true);
    final subscription = NanoRuntimeApi.instance.voicePartialStream.listen(
      apply,
    );
    _partialSub = subscription;
    final text = await NanoRuntimeApi.instance.startVoiceRecognition();
    await subscription.cancel();
    if (!mounted || epoch != _dictationEpoch) return;
    _partialSub = null;
    if (text != null) apply(text);
    setState(() => _listening = false);
    NanoFloatingWrapper.activeController?.setListening(false);
    if (_dictatedText.isEmpty) {
      _showHonestError('No se pudo reconocer el audio. Inténtalo de nuevo.');
    }
  }

  /// VOICE-NATURAL-01 — activa/detiene el modo conversación continua. Tap en ∞
  /// inicia el ciclo (hablar ↔ responder ↔ volver a escuchar); tap en ■ lo
  /// detiene con barge-in. El dictado del mic sigue intacto.
  Future<void> _toggleConversation() async {
    final notifier = ref.read(chatProvider.notifier);
    if (notifier.isVoiceConversationActive) {
      notifier.stopVoiceConversation();
      if (mounted) setState(() => _conversationActive = false);
      return;
    }
    if (_listening) return; // dictado en curso: no pisar el micrófono
    await ref.read(settingsProvider.notifier).setVoiceEnabled(true);
    if (!mounted) return;
    notifier.liveVoiceStatusText.value = 'Iniciando voz…';
    setState(() => _conversationActive = true);
    final completed = await notifier.startVoiceConversation();
    if (mounted) setState(() => _conversationActive = false);
    if (!completed && mounted) {
      // El ciclo terminó sin escuchar nada: fallo del reconocedor o silencio
      // instantáneo. Aviso honesto en vez de "no pasó nada".
      _showHonestError(
        'No se pudo escuchar nada. Verifica el micrófono y la conexión.',
      );
    }
  }

  /// Desplaza al final tras insertar un mensaje o recuperar el historial.
  void _scrollToBottom({bool forceJump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Guard: el widget puede desmontarse antes de que se ejecute el callback.
      if (!mounted || _isReadingMode || !_scrollController.hasClients) {
        return;
      }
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
      if (!mounted || _isReadingMode || !_scrollController.hasClients) {
        return;
      }
      final position = _scrollController.position;
      if (!position.isScrollingNotifier.value) {
        position.jumpTo(position.maxScrollExtent);
      }
    });
  }

  /// QUÉ HACE: Inicia una nueva sesión limpia archivando la anterior en el historial soberano.
  /// CÓMO FUNCIONA: Si hay mensajes, los persiste en ChatHistoryStore y resetea ChatNotifier.
  /// POR QUÉ: Permite al usuario comenzar un nuevo tema sin diálogos destructivos confusos.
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
