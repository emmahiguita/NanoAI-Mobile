part of 'live_voice_session.dart';

/// Manejador de eventos WebSocket y reconexión proactiva para [LiveVoiceSession].
///
/// QUÉ HACE:
/// Procesa audio entrante, transcripciones, `toolCall`, `sessionResumptionUpdate`, `GoAway`
/// y errores de conexión delegando reintentos escalonados a [LiveVoiceReconnector].
///
/// CÓMO FUNCIONA:
/// Despacha cada evento tipado de [GeminiLiveEvent] actualizando el estado de la sesión y
/// aplicando idempotencia en herramientas mediante [VoiceAgentTools.executeBatch].
///
/// POR QUÉ EXISTE:
/// Mantiene `live_voice_session.dart` enfocado en el ciclo de vida y < 160 líneas (SRP).
extension _LiveVoiceEventHandler on LiveVoiceSession {
  void _onWsEvent(GeminiLiveEvent event) {
    if (_disposed || _stopping) return;
    switch (event) {
      case GeminiLiveSetupComplete():
        _reconnector.markConnected();
        if (_setupCompleter?.isCompleted == false) _setupCompleter!.complete(true);
        _setState(LiveVoiceState.listening);
      case GeminiLiveAudioChunk(:final pcm24k):
        if (_discardAudio) return; // V04: descartar resto del turno interrumpido
        _setState(LiveVoiceState.speaking);
        speakerRms.value = LiveAudioChannel.normalizedPcmRms(pcm24k);
        unawaited(_audio.writePcm(pcm24k));
      case GeminiLiveTranscript():
        if (!_transcripts.isClosed) _transcripts.add(event);
        if (event.isUser) {
          unawaited(
            _micGate.handleUserTranscript(
              event.text,
              assistantSpeaking: _state == LiveVoiceState.speaking,
            ),
          );
        }
      case GeminiLiveInterrupted():
        _discardAudio = false; // el servidor ya cortó el turno; el siguiente audio es la respuesta nueva
        interruptedCount.value++;
        speakerRms.value = 0.0;
        unawaited(_audio.flushOutput());
        _setState(LiveVoiceState.listening);
      case GeminiLiveTurnComplete():
        _discardAudio = false; // generación terminada sin interrupción: reanudar reproducción
        speakerRms.value = 0.0;
        _setState(LiveVoiceState.listening);
      case GeminiLiveToolCall(:final functionCalls):
        unawaited(_handleToolCalls(functionCalls));
      case GeminiLiveSessionResumptionUpdate(:final newHandle, :final resumable):
        _reconnector.updateHandle(newHandle, resumable: resumable);
      case GeminiLiveGoAway():
        _triggerReconnect(immediate: true);
      case GeminiLiveError(:final message):
        _lastError = message;
        debugPrint('[live_voice] error: $message');
        if (_setupCompleter?.isCompleted == false) {
          _setupCompleter!.complete(false);
          _setState(LiveVoiceState.error);
          unawaited(stop());
        } else {
          _reconnector.markAttemptFailed(); // V16: 2 fallos seguidos → próxima sesión fresca
          _triggerReconnect(immediate: false);
        }
    }
  }

  void _triggerReconnect({required bool immediate}) {
    if (_disposed || _stopping) return;
    speakerRms.value = 0.0;
    final scheduled = _reconnector.schedule(
      immediate: immediate,
      onAttempt: (handle) async {
        if (_disposed || _stopping) return;
        final ok = await _client.connect(resumptionHandle: handle);
        if (!ok) _reconnector.markAttemptFailed(); // V16: fallo de red directo
        if (!ok && !_disposed && !_stopping) _triggerReconnect(immediate: false);
      },
    );
    if (scheduled) {
      _setState(LiveVoiceState.reconnecting);
    } else {
      _setState(LiveVoiceState.error);
      unawaited(stop());
    }
  }

  Future<void> _handleToolCalls(List<Map<String, dynamic>> calls) async {
    // V10: descartar toolCalls equivalentes a keywords ya disparadas por el router
    // (evita "siguiente" ×2, "sube volumen" ×2 en el mismo turno).
    final filtered = calls.where((c) {
      final name = '${c['name'] ?? ''}';
      final rawArgs = c['args'];
      final args = rawArgs is Map
          ? Map<String, dynamic>.from(rawArgs)
          : <String, dynamic>{};
      return !VoiceKeywordRouter.suppressToolCall(name, args);
    }).toList();
    final responses = await VoiceAgentTools.executeBatch(filtered);
    if (!_disposed && isActive && responses.isNotEmpty) {
      _client.sendToolResponse(responses);
    }
  }
}
