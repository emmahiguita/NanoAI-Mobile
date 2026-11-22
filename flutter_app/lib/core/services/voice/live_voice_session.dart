import 'dart:async';

import 'package:flutter/foundation.dart';

import 'gemini_live_client.dart';
import 'live_audio_channel.dart';
import 'voice_agent_tools.dart';

enum LiveVoiceState { idle, connecting, listening, speaking, error }

/// Orquestador full-duplex de conversación hiper-natural por voz.
///
/// QUÉ HACE: conecta captura/reproducción PCM nativa con Gemini Live WebSocket.
/// CÓMO FUNCIONA: transmite el micrófono continuo, reproduce audio al vuelo y
/// limpia el buffer de salida en <20ms cuando el servidor detecta barge-in.
/// POR QUÉ: elimina la latencia por turnos y expone RMS real para la UI.
class LiveVoiceSession extends ChangeNotifier {
  LiveVoiceSession({
    required LiveAudioChannel audio,
    required GeminiLiveClient client,
  }) : _audio = audio,
       _client = client;

  final LiveAudioChannel _audio;
  final GeminiLiveClient _client;

  final ValueNotifier<double> micRms = ValueNotifier<double>(0.0);
  final ValueNotifier<double> speakerRms = ValueNotifier<double>(0.0);
  final _transcripts = StreamController<GeminiLiveTranscript>.broadcast();

  StreamSubscription<LiveMicFrame>? _micSub;
  StreamSubscription<GeminiLiveEvent>? _wsSub;
  LiveVoiceState _state = LiveVoiceState.idle;
  String? _lastError;
  bool _disposed = false;
  bool _stopping = false;

  LiveVoiceState get state => _state;
  String? get lastError => _lastError;
  bool get isActive =>
      _state == LiveVoiceState.connecting ||
      _state == LiveVoiceState.listening ||
      _state == LiveVoiceState.speaking;
  Stream<GeminiLiveTranscript> get transcripts => _transcripts.stream;

  Future<bool> start() async {
    if (_disposed || isActive) return false;
    _lastError = null;
    _setState(LiveVoiceState.connecting);

    final setupReady = Completer<bool>();
    _wsSub = _client.events.listen((event) {
      if (_disposed) return;
      switch (event) {
        case GeminiLiveSetupComplete():
          if (!setupReady.isCompleted) setupReady.complete(true);
          _setState(LiveVoiceState.listening);
        case GeminiLiveAudioChunk(:final pcm24k):
          _setState(LiveVoiceState.speaking);
          speakerRms.value = LiveAudioChannel.normalizedPcmRms(pcm24k);
          unawaited(_audio.writePcm(pcm24k));
        case GeminiLiveTranscript():
          if (!_transcripts.isClosed) _transcripts.add(event);
        case GeminiLiveInterrupted():
          speakerRms.value = 0.0;
          unawaited(_audio.flushOutput());
          _setState(LiveVoiceState.listening);
        case GeminiLiveTurnComplete():
          speakerRms.value = 0.0;
          _setState(LiveVoiceState.listening);
        case GeminiLiveToolCall(:final functionCalls):
          unawaited(_handleToolCalls(functionCalls));
        case GeminiLiveError(:final message):
          _lastError = message;
          if (!setupReady.isCompleted) setupReady.complete(false);
          _setState(LiveVoiceState.error);
          unawaited(stop());
      }
    });

    final connected = await _client.connect();
    if (!connected) {
      await stop();
      return false;
    }

    final ok = await setupReady.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () => false,
    );
    if (!ok || _disposed) {
      await stop();
      return false;
    }

    final audioStarted = await _audio.startDuplex();
    if (!audioStarted || _disposed) {
      _lastError ??= 'No se pudo iniciar el audio full-duplex del micrófono.';
      await stop();
      return false;
    }

    _micSub = _audio.micFrames.listen((frame) {
      if (_disposed || !isActive) return;
      micRms.value = frame.rms;
      _client.sendPcmChunk(frame.pcm);
    });
    return true;
  }

  /// Interrupción manual opcional (el barge-in por voz también es automático).
  Future<void> interrupt() async {
    if (!isActive) return;
    speakerRms.value = 0.0;
    await _audio.flushOutput();
    _setState(LiveVoiceState.listening);
  }

  Future<void> stop() async {
    if (_stopping) return;
    _stopping = true;
    try {
      await _micSub?.cancel();
      _micSub = null;
      await _wsSub?.cancel();
      _wsSub = null;
      await _audio.stopDuplex();
      await _client.close();
      micRms.value = 0.0;
      speakerRms.value = 0.0;
      if (!_disposed && _state != LiveVoiceState.error) {
        _setState(LiveVoiceState.idle);
      }
    } finally {
      _stopping = false;
    }
  }

  Future<void> _handleToolCalls(List<Map<String, dynamic>> calls) async {
    final responses = <Map<String, dynamic>>[];
    for (final call in calls) {
      final id = call['id']?.toString() ?? '';
      final name = call['name']?.toString() ?? '';
      final rawArgs = call['args'];
      final args = rawArgs is Map<String, dynamic>
          ? rawArgs
          : rawArgs is Map
          ? Map<String, dynamic>.from(rawArgs)
          : <String, dynamic>{};
      final result = await VoiceAgentTools.execute(name, args);
      responses.add({
        if (id.isNotEmpty) 'id': id,
        'name': name,
        'response': result,
      });
    }
    if (!_disposed && isActive && responses.isNotEmpty) {
      _client.sendToolResponse(responses);
    }
  }

  void _setState(LiveVoiceState next) {
    if (_disposed || _state == next) return;
    _state = next;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(
      stop().whenComplete(() async {
        micRms.dispose();
        speakerRms.dispose();
        await _transcripts.close();
      }),
    );
    super.dispose();
  }
}
