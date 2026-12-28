part of 'automation_dashboard_voice_controller.dart';

/// Extensión de voz en vivo (Gemini Live + bucle continuo por turnos) para Inicio.
///
/// QUÉ HACE: ejecuta el modo voz directamente dentro del módulo Automatización
/// (sin redirigir a `/chat`), intentando primero Gemini Live full-duplex y
/// cayendo a STT + `ChatVoiceActionInterceptor` + OpenAI/Android TTS con
/// `NanoVoiceForegroundService` activo.
/// CÓMO FUNCIONA: actualiza `liveAudioLevel` y `liveStatusText` en tiempo real
/// para la barra visual del dashboard y libera todo recurso al detener.
/// POR QUÉ EXISTE: mantiene `automation_dashboard_voice_controller.dart` < 190 líneas.
extension _AutomationDashboardLiveVoice on AutomationVoiceController {
  Future<String?> _readGeminiKey() async {
    try {
      final key = await ApiProviderSettingsStore.shared.readApiKey(
        ApiProviderKind.gemini,
      );
      final trimmed = key?.trim() ?? '';
      return trimmed.isEmpty ? null : trimmed;
    } catch (e) {
      debugPrint('[voice-dash] gemini key read error: $e');
      return null;
    }
  }

  Future<bool> _tryStartFullDuplex(int generation) async {
    final key = await _readGeminiKey();
    if (key == null || !_active(generation)) return false;

    final live = LiveVoiceFactory.create(geminiApiKey: key);
    _liveSession = live;
    final done = Completer<void>();

    void syncRms() {
      liveAudioLevel.value = live.state == LiveVoiceState.speaking
          ? live.speakerRms.value
          : live.micRms.value;
    }

    void syncState() {
      if (!_active(generation) || !live.isActive) {
        if (!done.isCompleted) done.complete();
        return;
      }
      liveStatusText.value = live.state == LiveVoiceState.speaking
          ? 'Nano hablando… (puedes interrumpir)'
          : 'Voz en vivo activa · habla ahora';
    }

    final txBuffer = StringBuffer();
    bool? lastIsUser;
    final txSub = live.transcripts.listen((tx) {
      if (!_active(generation) || tx.text.isEmpty) return;
      if (lastIsUser != null && lastIsUser != tx.isUser) {
        txBuffer.clear();
      }
      lastIsUser = tx.isUser;
      NanoPcmWavEncoder.appendLiveTranscriptToken(txBuffer, tx.text);
      final clean = txBuffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
      if (clean.isEmpty) return;
      liveStatusText.value = tx.isUser ? '"$clean"' : clean;
    });

    live.micRms.addListener(syncRms);
    live.speakerRms.addListener(syncRms);
    live.addListener(syncState);
    try {
      final startedAt = DateTime.now();
      if (!await live.start()) {
        debugPrint('[voice-dash] live.start() failed: ${live.lastError}');
        return false;
      }
      syncState();
      if (_active(generation) && live.isActive) await done.future;
      final elapsed = DateTime.now().difference(startedAt).inSeconds;
      if (live.lastError != null && elapsed < 4) {
        debugPrint('[voice-dash] live ended early (${elapsed}s): ${live.lastError}');
        return false;
      }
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

  Future<void> _runTurnBasedConversation(
    int generation, {
    required Future<dynamic> Function(String transcript) onTurn,
  }) async {
    var silentWindows = 0;
    const maxSilentWindows = 12;
    await NanoRuntimeApi.instance.setVoiceSessionActive(true);
    try {
      while (_active(generation)) {
        liveStatusText.value = silentWindows > 0
            ? 'Escuchando en segundo plano…'
            : 'Escuchando… habla ahora';
        final partialSub = NanoRuntimeApi.instance.voicePartialStream.listen((p) {
          final clean = p.trim();
          if (_active(generation) && clean.isNotEmpty) {
            liveStatusText.value = '"$clean"';
          }
        });
        final rmsSub = NanoRuntimeApi.instance.voiceRmsStream.listen((rms) {
          if (_active(generation)) liveAudioLevel.value = rms;
        });
        final turn = await voiceSession.pushToTalk(
          owner: _owner,
          resolveGoal: false,
        );
        await partialSub.cancel();
        await rmsSub.cancel();
        final activeNow = _active(generation);
        final ownedNow = voiceSession.isOwnedBy(_owner);
        if (!activeNow || !ownedNow) {
          debugPrint(
            '[voice-dash] break: active=$activeNow owned=$ownedNow disposed=${voiceSession.isDisposed}',
          );
          break;
        }
        final transcript = turn?.transcript.trim() ?? '';
        if (transcript.isEmpty) {
          silentWindows++;
          if (silentWindows < maxSilentWindows) continue;
          liveStatusText.value = 'Sesión en pausa por inactividad.';
          break;
        }
        silentWindows = 0;
        if (RegExp(r'^(?:det[eé]n|apaga|para)\s+(?:la\s+)?voz|deja\s+de\s+escuchar$', caseSensitive: false)
            .hasMatch(transcript)) {
          liveStatusText.value = 'Voz detenida.';
          break;
        }
        liveStatusText.value = 'Ejecutando "$transcript"…';

        String spokenText;
        final intercepted = await ChatVoiceActionInterceptor.tryHandle(transcript);
        if (intercepted != null) {
          spokenText = NanoVoiceCommandClassifier.cleanSpokenFeedback(intercepted);
        } else {
          final result = await onTurn(transcript);
          if (!_active(generation)) break;
          spokenText = result is AutomationResult
              ? NanoVoiceCommandClassifier.cleanSpokenFeedback(
                  AutomationDashboardRunner.spokenResult(result),
                )
              : 'Listo.';
        }
        if (!_active(generation) || spokenText.isEmpty) continue;
        liveStatusText.value = spokenText;
        await _speakDashboardReply(spokenText);
      }
    } finally {
      liveAudioLevel.value = 0.0;
      await NanoRuntimeApi.instance.setVoiceSessionActive(false);
    }
  }

  Future<void> _speakDashboardReply(String text) async {
    if (LiveAudioChannel.audioOutputMuted.value) return;
    final sherpa = _sherpaTts ??= SherpaTtsSynthesisBackend(
      fallback: AndroidSpeechSynthesisBackend(),
      rmsOut: liveAudioLevel,
    );
    final tts = _openAiSpeech ??= OpenAiSpeechSynthesisBackend(
      fallback: sherpa,
      rmsOut: liveAudioLevel,
    );
    await tts.speakAndWait(text, onlineVoice: true);
  }
}
