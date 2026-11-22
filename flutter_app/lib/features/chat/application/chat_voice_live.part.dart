part of 'chat_voice_coordinator.dart';

/// Extensión de streaming bidireccional Gemini Live y OmniVoice para [ChatVoiceCoordinator].
extension ChatVoiceLiveExtension on ChatVoiceCoordinator {
  /// Indica si el usuario seleccionó un perfil de voz clonada OmniVoice.
  Future<bool> hasSelectedOmniVoiceProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = prefs.getString('nano_omnivoice_profile_id')?.trim() ?? '';
      return id.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Sintetiza con el perfil OmniVoice seleccionado o cae a Android TTS.
  Future<bool> speakOmniVoiceOrFallback(String text) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final profileId = prefs.getString('nano_omnivoice_profile_id')?.trim();
      final serverUrl =
          prefs.getString('nano_omnivoice_server_url')?.trim() ??
          'http://127.0.0.1:3900';
      if (profileId != null && profileId.isNotEmpty) {
        final client = OmniVoiceClient(baseUrl: serverUrl);
        final backend = OmniVoiceSynthesisBackend(
          client: client,
          profileIdProvider: () => profileId,
          fallback: _synthesis,
          rmsOut: liveAudioLevel,
        );
        _activeOmniBackend = backend;
        liveStatusText.value = 'Respondiendo con OmniVoice…';
        try {
          return await backend.speakAndWait(text, onlineVoice: true);
        } finally {
          if (identical(_activeOmniBackend, backend)) {
            _activeOmniBackend = null;
          }
          client.dispose();
        }
      }
    } catch (_) {}
    return speakNaturalOrSystemFallback(text);
  }

  /// Sintetiza con voz neural OpenAI TTS si hay clave; si no, usa Android TTS.
  Future<bool> speakNaturalOrSystemFallback(String text) async {
    final openAiTts = _activeOpenAiSpeech ??= OpenAiSpeechSynthesisBackend(
      fallback: _synthesis,
      rmsOut: liveAudioLevel,
    );
    return openAiTts.speakAndWait(text, onlineVoice: true);
  }

  /// Resuelve la API key de Gemini desde el almacén cifrado de la plataforma.
  Future<String?> resolveGeminiApiKey() async {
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

  /// Inicia sesión full-duplex Gemini Live si hay clave válida; null si falla.
  Future<LiveVoiceSession?> startLiveVoiceSession({
    required String geminiApiKey,
    String voiceName = 'Aoede',
  }) async {
    if (geminiApiKey.trim().isEmpty) return null;
    await _liveSession?.stop();
    _liveSession?.dispose();
    final live = LiveVoiceFactory.create(
      geminiApiKey: geminiApiKey,
      voiceName: voiceName,
    );
    _liveSession = live;
    if (!await live.start()) {
      await live.stop();
      live.dispose();
      _liveSession = null;
      return null;
    }
    return live;
  }

  /// Ejecuta la sesión full-duplex o el bucle por turnos con OmniVoice/TTS.
  Future<bool> _runCoordinatorConversation({
    required Future<String?> Function(String transcript) onTranscriptReady,
    required bool Function() isMounted,
    void Function(String text, {required bool isUser})? onLiveTranscript,
  }) async {
    var turnsCompleted = 0;
    var silentRetries = 0;
    try {
      final hasOmniProfile = await hasSelectedOmniVoiceProfile();
      final geminiKey = hasOmniProfile ? null : await resolveGeminiApiKey();
      if (geminiKey != null && _voiceConversationActive && isMounted()) {
        final ranLive = await _runFullDuplexLoop(
          geminiApiKey: geminiKey,
          isMounted: isMounted,
          onLiveTranscript: onLiveTranscript,
        );
        if (ranLive) return true;
      }
      while (_voiceConversationActive && isMounted()) {
        final turn = await voiceSession.pushToTalk(
          owner: _conversationOwner,
          resolveGoal: false,
        );
        if (!_voiceConversationActive ||
            !voiceSession.isOwnedBy(_conversationOwner)) {
          break;
        }
        final transcript = turn?.transcript.trim() ?? '';
        if (transcript.isEmpty) {
          if (turnsCompleted > 0 && silentRetries < 1) {
            silentRetries++;
            continue;
          }
          break;
        }
        silentRetries = 0;
        final answer = await onTranscriptReady(transcript);
        turnsCompleted++;
        if (!_voiceConversationActive ||
            !voiceSession.isOwnedBy(_conversationOwner) ||
            answer == null ||
            answer.isEmpty) {
          break;
        }
        final spoken = hasOmniProfile
            ? await speakOmniVoiceOrFallback(automationSpokenReason(answer))
            : await speakNaturalOrSystemFallback(automationSpokenReason(answer));
        if (!spoken) break;
      }
    } finally {
      await voiceSession.stop(owner: _conversationOwner);
      _voiceConversationActive = false;
      _voiceConversationRunning = false;
    }
    return turnsCompleted > 0;
  }

  /// Ejecuta la sesión full-duplex hasta que el usuario detenga o cierre el stream.
  Future<bool> _runFullDuplexLoop({
    required String geminiApiKey,
    required bool Function() isMounted,
    void Function(String text, {required bool isUser})? onLiveTranscript,
  }) async {
    final live = await startLiveVoiceSession(geminiApiKey: geminiApiKey);
    if (live == null) return false;
    final done = Completer<void>();
    final buffer = StringBuffer();
    bool? lastIsUser;

    void flushBufferedTurn() {
      final text = buffer.toString().trim();
      final isUser = lastIsUser;
      buffer.clear();
      if (text.isNotEmpty && isUser != null) {
        onLiveTranscript?.call(text, isUser: isUser);
      }
    }

    void syncRms() {
      liveAudioLevel.value = live.state == LiveVoiceState.speaking
          ? live.speakerRms.value
          : live.micRms.value;
    }

    void onSessionChange() {
      if (!live.isActive || !_voiceConversationActive || !isMounted()) {
        if (!done.isCompleted) done.complete();
      }
    }

    final txSub = live.transcripts.listen((tx) {
      final clean = tx.text.trim();
      if (clean.isEmpty) return;
      if (lastIsUser != null && lastIsUser != tx.isUser) {
        flushBufferedTurn();
      }
      lastIsUser = tx.isUser;
      if (buffer.isNotEmpty) buffer.write(' ');
      buffer.write(clean);
      liveStatusText.value = tx.isUser ? '"$clean"' : clean;
    });

    live.micRms.addListener(syncRms);
    live.speakerRms.addListener(syncRms);
    live.addListener(onSessionChange);
    liveStatusText.value = 'Voz en vivo activa';
    try {
      if (live.isActive && _voiceConversationActive && isMounted()) {
        await done.future;
      }
      return true;
    } finally {
      flushBufferedTurn();
      await txSub.cancel();
      live.micRms.removeListener(syncRms);
      live.speakerRms.removeListener(syncRms);
      live.removeListener(onSessionChange);
      liveAudioLevel.value = 0.0;
      liveStatusText.value = '';
      await live.stop();
      if (identical(_liveSession, live)) _liveSession = null;
      live.dispose();
    }
  }
}
