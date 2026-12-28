part of 'nano_nav_search_panel.dart';

// QUÉ HACE: Gestiona el ciclo completo de dictado ASR e inyección automática de comandos en la barra.
// CÓMO FUNCIONA: Escucha parciales sin cancelar prematuramente antes del evento final de iOS/Android
// y despacha órdenes de navegación, YouTube o búsqueda cuando termina el dictado.
// POR QUÉ EXISTE: Separa la máquina de estados del micrófono para mantener cada archivo < 160 líneas.
extension _NanoNavDictation on _NanoNavSearchPanelState {
  /// Alterna entre iniciar dictado ASR y finalizarlo conservando lo hablado hasta ese momento.
  Future<void> _toggleDictation() async {
    if (_dictating) {
      if (_finishingDictation) return;
      _finishingDictation = true;
      await NanoRuntimeApi.instance.finishVoiceRecognition();
      return;
    }
    await _voiceSubscription?.cancel();
    if (!mounted) return;
    final generation = ++_dictationGeneration;
    _lastPartial = '';
    _finishingDictation = false;
    _setDictating(true);
    _voiceSubscription = NanoRuntimeApi.instance.voicePartialStream.listen(
      (text) {
        if (!mounted || !_dictating || generation != _dictationGeneration) return;
        _lastPartial = text.trim();
        _controller.text = text;
        _controller.selection = TextSelection.collapsed(offset: text.length);
      },
      onError: (_) => unawaited(_cancelDictation()),
    );
    try {
      final contacts = VoiceActionOrchestrator.shared.cachedContactNames;
      final hints = VoiceTranscriptRescorer.buildBiasingHints(contactNames: contacts);
      final recognized = await NanoHybridSttService.instance.captureAndTranscribe(
        manualDictation: true,
        biasingHints: hints,
        knownContacts: contacts,
      );
      if (!mounted || generation != _dictationGeneration) return;
      final candidate = recognized?.trim();
      final finalText = (candidate != null && candidate.isNotEmpty)
          ? candidate
          : _lastPartial;
      await _cleanupDictationState(generation);
      if (finalText.isNotEmpty) {
        _dispatchRecognizedVoice(finalText);
      } else {
        _showDictationNotice(
          'No se detectó voz. Intenta hablar más cerca del micrófono.',
        );
      }
    } catch (_) {
      await _cleanupDictationState(generation);
      if (mounted) {
        _showDictationNotice('No se pudo iniciar el reconocimiento de voz.');
      }
    }
  }

  /// Limpia únicamente la suscripción y bandera del turno indicado sin abortar resultados previos.
  Future<void> _cleanupDictationState(int generation) async {
    if (generation != _dictationGeneration) return;
    await _voiceSubscription?.cancel();
    _voiceSubscription = null;
    _finishingDictation = false;
    _setDictating(false);
  }

  /// Aborta el micrófono en curso cuando el usuario envía manualmente o cambia de módulo.
  Future<void> _cancelDictation() async {
    final gen = ++_dictationGeneration;
    _lastPartial = '';
    _finishingDictation = false;
    await _voiceSubscription?.cancel();
    _voiceSubscription = null;
    _setDictating(false);
    if (gen == _dictationGeneration) {
      await NanoRuntimeApi.instance.cancelVoiceRecognition();
    }
  }
}
