part of 'nano_assistant_conversation.dart';

/// Extensión de conversación full-duplex Gemini Live para [NanoAssistantConversation].
extension _NanoAssistantLive on NanoAssistantConversation {
  Future<String?> _resolveGeminiApiKey() async {
    try {
      final key = await ApiProviderSettingsStore.shared.readApiKey(
        ApiProviderKind.gemini,
      );
      final trimmed = key?.trim() ?? '';
      return trimmed.isEmpty ? null : trimmed;
    } catch (_) {
      return null;
    }
  }

  /// Ejecuta el modo full-duplex si hay clave Gemini y no se eligió perfil OmniVoice.
  Future<bool> _tryStartFullDuplex(NanoAiController controller) async {
    if (voicePreference.value == false ||
        omniVoice.selectedProfileId != null) {
      return false;
    }
    final key = await _resolveGeminiApiKey();
    if (key == null || !_current(controller)) return false;

    final live = LiveVoiceFactory.create(geminiApiKey: key);
    _liveSession = live;
    final done = Completer<void>();

    void syncRms() {
      liveAudioLevel.value = live.state == LiveVoiceState.speaking
          ? live.speakerRms.value
          : live.micRms.value;
    }

    void syncState() {
      if (!_current(controller) || !live.isActive) {
        if (!done.isCompleted) done.complete();
        return;
      }
      final next = live.state == LiveVoiceState.speaking
          ? NanoVoiceConversationPhase.speaking
          : NanoVoiceConversationPhase.listening;
      _setPhase(next);
      controller.setListening(next == NanoVoiceConversationPhase.listening);
    }

    final txSub = live.transcripts.listen((tx) {
      if (!_current(controller)) return;
      final clean = tx.text.trim();
      if (clean.isEmpty) return;
      if (tx.isUser) {
        lastTranscript = clean;
        controller.reportStatus('"$clean"');
      } else {
        controller.reportStatus(clean);
      }
    });

    live.micRms.addListener(syncRms);
    live.speakerRms.addListener(syncRms);
    live.addListener(syncState);

    try {
      if (!await live.start()) return false;
      syncState();
      controller.reportStatus('Voz en vivo activa (puedes interrumpir hablando)');
      if (_current(controller) && live.isActive) await done.future;
      return true;
    } finally {
      await txSub.cancel();
      live.micRms.removeListener(syncRms);
      live.speakerRms.removeListener(syncRms);
      live.removeListener(syncState);
      liveAudioLevel.value = 0.0;
      await live.stop();
      if (identical(_liveSession, live)) _liveSession = null;
      live.dispose();
    }
  }

  /// Bucle fallback por turnos (STT -> LLM -> TTS) cuando no hay Gemini Live.
  Future<void> _runTurnBasedLoop(
    NanoAiController controller,
    NanoProvider? provider,
    void Function(StreamSubscription<String>?) setPartialSub,
  ) async {
    final onDevice = provider?.isOnDevice?.call();
    final history = <Map<String, String>>[];
    var retrying = false;
    while (_current(controller)) {
      _setPhase(NanoVoiceConversationPhase.listening);
      controller.setListening(true);
      controller.reportStatus(
        retrying ? 'No entendí. Puedes repetir…' : 'Escuchando… Habla ahora',
      );
      final sub = NanoRuntimeApi.instance.voicePartialStream.listen((part) {
        final clean = part.trim();
        if (_current(controller) &&
            phase == NanoVoiceConversationPhase.listening &&
            clean.isNotEmpty) {
          lastTranscript = clean;
          controller.reportStatus('"$clean"');
        }
      });
      setPartialSub(sub);
      final heard = await _session.pushToTalk(owner: _owner, resolveGoal: false);
      await sub.cancel();
      setPartialSub(null);
      if (!_current(controller) || !_session.isOwnedBy(_owner)) break;
      controller.setListening(false);
      final text = heard?.transcript.trim() ?? '';
      if (text.isEmpty) {
        if (history.isNotEmpty && !retrying) {
          retrying = true;
          continue;
        }
        controller.reportStatus('No se reconoció voz. Revisa el micrófono o vuelve a conversar.');
        break;
      }
      if (provider?.isOnDevice?.call() != onDevice) {
        controller.reportStatus('Cambió el destino de la consulta. Inicia otra sesión de voz.');
        break;
      }
      retrying = false;
      lastTranscript = text;
      _setPhase(NanoVoiceConversationPhase.thinking);
      final lower = text.toLowerCase();
      final isActionCommand =
          (text.startsWith('@') && !text.startsWith('@@')) ||
          RegExp(
            r'^(abre|abrir|env[ií]a|enviar|manda|mandar|busca|buscar|navega|toma una captura|captura|comparte|compartir)\b',
          ).hasMatch(lower);
      final result = await controller.submit(
        text,
        requestedMode: isActionCommand ? NanoMode.action : null,
        selectedIds: provider == null ? const [] : [provider.id],
        voice: (owner: _owner, history: jsonEncode(history)),
      );
      if (!_current(controller) || !_session.isOwnedBy(_owner)) break;
      if (result.outcome != NanoTurnOutcome.answered || result.text.trim().isEmpty) break;
      history.add({'usuario': NanoAssistantConversation._short(text), 'nano': NanoAssistantConversation._short(result.text)});
      if (history.length > 4) history.removeAt(0);

      _setPhase(NanoVoiceConversationPhase.speaking);
      controller.reportStatus('Nano respondiendo… (toca Interrumpir para hablar)');
      final spoken = await _speakTurnText(result.text);
      final interrupted = _interruption;
      if (interrupted != null) {
        await interrupted;
        _interruption = null;
        if (_current(controller)) continue;
      }
      if (!_current(controller) || !_session.isOwnedBy(_owner)) break;
      if (!spoken) {
        controller.reportStatus('La respuesta quedó escrita. No se completó la lectura.');
        break;
      }
    }
  }

  Future<bool> _speakTurnText(String text) async {
    final online = voicePreference.value != false;
    final profileId = omniVoice.selectedProfileId;
    if (profileId != null && profileId.isNotEmpty) {
      final url = omniVoice.serverUrl;
      if (_omniClient == null || _omniClientUrl != url) {
        _omniClient?.dispose();
        _omniClient = OmniVoiceClient(baseUrl: url);
        _omniClientUrl = url;
        _omniSynthesis = OmniVoiceSynthesisBackend(
          client: _omniClient!,
          profileIdProvider: () => omniVoice.selectedProfileId,
          fallback: AndroidSpeechSynthesisBackend(),
          rmsOut: liveAudioLevel,
        );
      }
      return _omniSynthesis!.speakAndWait(text, onlineVoice: online);
    }
    final openAiTts = _openAiSpeech ??= OpenAiSpeechSynthesisBackend(
      fallback: AndroidSpeechSynthesisBackend(),
      rmsOut: liveAudioLevel,
    );
    return openAiTts.speakAndWait(text, onlineVoice: online);
  }
}
