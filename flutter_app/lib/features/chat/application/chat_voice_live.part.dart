part of 'chat_voice_coordinator.dart';

/// Extensión de streaming bidireccional Gemini Live y conversación por turnos para [ChatVoiceCoordinator].
///
/// QUÉ HACE:
/// Ejecuta la conversación continua conectando el nivel RMS y el estado en vivo de [ChatLiveVoiceBar]
/// tanto en modo Gemini Live full-duplex como en el bucle híbrido por turnos.
///
/// CÓMO FUNCIONA:
/// 1. En Gemini Live, une sub-tokens con [NanoPcmWavEncoder.appendLiveTranscriptToken] sin romper sílabas.
/// 2. En modo por turnos, suscribe `voiceRmsStream` y actualiza `liveStatusText` en cada fase.
extension ChatVoiceLiveExtension on ChatVoiceCoordinator {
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

  /// Ejecuta la sesión full-duplex o el bucle por turnos con telemetría RMS en vivo.
  Future<bool> _runCoordinatorConversation({
    required Future<String?> Function(String transcript) onTranscriptReady,
    required bool Function() isMounted,
    void Function(String text, {required bool isUser})? onLiveTranscript,
  }) async {
    var turnsCompleted = 0;
    var silentRetries = 0;
    try {
      final hasOmniProfile = await hasSelectedOmniVoiceProfile();
      // La voz clonada no deshabilita Gemini Live: la conversación natural en tiempo
      // real es prioridad; OmniVoice sigue aplicando al bucle por turnos (fallback).
      final geminiKey = await resolveGeminiApiKey();
      if (geminiKey != null && _voiceConversationActive && isMounted()) {
        final ranLive = await _runFullDuplexLoop(
          geminiApiKey: geminiKey,
          isMounted: isMounted,
          onLiveTranscript: onLiveTranscript,
        );
        if (ranLive) return true;
      }
      await NanoRuntimeApi.instance.setVoiceSessionActive(true);
      final rmsSub = NanoRuntimeApi.instance.voiceRmsStream.listen((rms) {
        if (_voiceConversationActive) liveAudioLevel.value = rms;
      });
      final partialSub = NanoRuntimeApi.instance.voicePartialStream.listen((part) {
        final clean = part.trim();
        if (_voiceConversationActive && clean.isNotEmpty) {
          liveStatusText.value = '"$clean"';
        }
      });
      try {
        while (_voiceConversationActive && isMounted()) {
          liveStatusText.value = silentRetries > 0
              ? 'En espera… habla cuando quieras'
              : 'Escuchando… habla ahora';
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
            if (silentRetries < 12) {
              silentRetries++;
              continue;
            }
            break;
          }
          silentRetries = 0;
          liveAudioLevel.value = 0.0;
          liveStatusText.value = 'Procesando: "$transcript"';
          final answer = await onTranscriptReady(transcript);
          turnsCompleted++;
          if (!_voiceConversationActive ||
              !voiceSession.isOwnedBy(_conversationOwner) ||
              answer == null ||
              answer.isEmpty) {
            break;
          }
          if (_ref.read(settingsProvider).voiceEnabled) {
            liveStatusText.value = 'Nano respondiendo…';
            final spoken = hasOmniProfile
                ? await speakOmniVoiceOrFallback(automationSpokenReason(answer))
                : await speakNaturalOrSystemFallback(automationSpokenReason(answer));
            if (!spoken && _ref.read(settingsProvider).voiceEnabled) break;
          } else {
            liveStatusText.value = 'Respuesta lista (audio silenciado)';
          }
        }
      } finally {
        await rmsSub.cancel();
        await partialSub.cancel();
        liveAudioLevel.value = 0.0;
        liveStatusText.value = '';
        await NanoRuntimeApi.instance.setVoiceSessionActive(false);
      }
    } finally {
      await voiceSession.stop(owner: _conversationOwner);
      _voiceConversationActive = false;
      _voiceConversationRunning = false;
    }
    return turnsCompleted > 0;
  }

  /// Ejecuta la sesión full-duplex preservando palabras completas en las transcripciones.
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

    void flushBufferedTurn({bool truncated = false}) {
      var text = buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
      final isUser = lastIsUser;
      buffer.clear();
      if (text.isEmpty || isUser == null) return;
      if (truncated && !isUser && !text.endsWith('…')) text = '$text…';
      onLiveTranscript?.call(text, isUser: isUser);
    }
    void onInterrupted() => flushBufferedTurn(truncated: true);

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
      if (tx.text.isEmpty) return;
      if (lastIsUser != null && lastIsUser != tx.isUser) {
        flushBufferedTurn();
      }
      lastIsUser = tx.isUser;
      NanoPcmWavEncoder.appendLiveTranscriptToken(buffer, tx.text);
      final currentText = buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
      if (currentText.isNotEmpty) {
        liveStatusText.value = tx.isUser ? '"$currentText"' : currentText;
      }
    });

    live.micRms.addListener(syncRms);
    live.speakerRms.addListener(syncRms);
    live.interruptedCount.addListener(onInterrupted);
    live.addListener(onSessionChange);
    liveStatusText.value = 'Voz en vivo activa · habla con naturalidad';
    try {
      final startedAt = DateTime.now();
      if (live.isActive && _voiceConversationActive && isMounted()) {
        await done.future;
      }
      final elapsed = DateTime.now().difference(startedAt).inSeconds;
      if (live.lastError != null && elapsed < 4) {
        debugPrint('[voice-chat] live ended early (${elapsed}s): ${live.lastError}');
        return false;
      }
      return true;
    } finally {
      flushBufferedTurn();
      await txSub.cancel();
      live.micRms.removeListener(syncRms);
      live.speakerRms.removeListener(syncRms);
      live.interruptedCount.removeListener(onInterrupted);
      live.removeListener(onSessionChange);
      liveAudioLevel.value = 0.0;
      liveStatusText.value = '';
      await live.stop();
      if (identical(_liveSession, live)) _liveSession = null;
      live.dispose();
    }
  }
}
