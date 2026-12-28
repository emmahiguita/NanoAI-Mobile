import 'dart:async';

import 'package:flutter/foundation.dart';

import 'gemini_live_client.dart';
import 'live_audio_channel.dart';
import 'live_screen_vision_streamer.dart';
import 'live_voice_mic_gate.dart';
import 'live_voice_reconnector.dart';
import 'voice_agent_system_tools.dart';
import 'voice_agent_tools.dart';
import 'voice_keyword_router.dart';

part 'live_voice_event_handler.part.dart';

enum LiveVoiceState { idle, connecting, listening, speaking, reconnecting, error }

/// Orquestador full-duplex de voz + visión en vivo con limpieza neuronal y `sessionResumption`.
///
/// QUÉ HACE:
/// Coordina el ciclo de vida de audio full-duplex ([LiveAudioChannel]), front-end neuronal
/// GTCRN + Silero VAD ([LiveVoiceMicGate]), visión en vivo ([LiveScreenVisionStreamer])
/// y conexión WebSocket ([GeminiLiveClient]).
///
/// CÓMO FUNCIONA:
/// Arranca el stream multimodal, calienta los modelos neuronales en segundo plano, filtra
/// ruido/barge-in falso por cada frame PCM y libera todo determinísticamente en `dispose()`.
///
/// POR QUÉ EXISTE:
/// Unifica voz natural, anti-ruido y reconexión sin cortes en un dueño claro (< 150 líneas).
class LiveVoiceSession extends ChangeNotifier {
  LiveVoiceSession({
    required LiveAudioChannel audio,
    required GeminiLiveClient client,
  }) : _audio = audio,
       _client = client,
       _vision = LiveScreenVisionStreamer(client: client);

  final LiveAudioChannel _audio;
  final GeminiLiveClient _client;
  final LiveScreenVisionStreamer _vision;
  final LiveVoiceReconnector _reconnector = LiveVoiceReconnector();
  final LiveVoiceMicGate _micGate = LiveVoiceMicGate();

  final ValueNotifier<double> micRms = ValueNotifier<double>(0.0);
  final ValueNotifier<double> speakerRms = ValueNotifier<double>(0.0);
  /// Contador incremental de interrupciones (*barge-in*) para truncar historial hablado.
  final ValueNotifier<int> interruptedCount = ValueNotifier<int>(0);
  final _transcripts = StreamController<GeminiLiveTranscript>.broadcast();

  StreamSubscription<LiveMicFrame>? _micSub;
  StreamSubscription<GeminiLiveEvent>? _wsSub;
  Completer<bool>? _setupCompleter;
  LiveVoiceState _state = LiveVoiceState.idle;
  String? _lastError;
  bool _disposed = false;
  Future<void>? _stopFuture;
  bool get _stopping => _stopFuture != null;

  /// V04: mientras sea `true`, el audio del servidor se descarta (interrupción manual
  /// pendiente) hasta recibir `interrupted` o `turnComplete`.
  bool _discardAudio = false;

  /// V14: callback de visión previo para restaurarlo al detener, sin pisar otra sesión.
  Future<bool> Function(bool enabled)? _previousVisionToggle;

  LiveVoiceState get state => _state;
  String? get lastError => _lastError;
  ValueNotifier<bool> get visionActive => _vision.active;
  ValueNotifier<bool> get wakeWordStandby => _micGate.standby;
  bool get isActive =>
      _state == LiveVoiceState.connecting ||
      _state == LiveVoiceState.listening ||
      _state == LiveVoiceState.speaking ||
      _state == LiveVoiceState.reconnecting;
  Stream<GeminiLiveTranscript> get transcripts => _transcripts.stream;

  Future<bool> setScreenVision(bool enabled) async {
    if (_disposed || !isActive) return false;
    if (enabled) return _vision.start();
    _vision.stop();
    return true;
  }

  Future<bool> setWakeWordStandby(bool enabled) async {
    if (_disposed) return false;
    return _micGate.setStandby(enabled);
  }

  Future<bool> start() async {
    if (_disposed || isActive) return false;
    _lastError = null;
    _reconnector.cancel();
    _setState(LiveVoiceState.connecting);

    final setupReady = Completer<bool>();
    _setupCompleter = setupReady;
    _wsSub = _client.events.listen(_onWsEvent);

    if (!await _client.connect(resumptionHandle: _reconnector.handle)) {
      await stop();
      return false;
    }
    final ok = await setupReady.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () => false,
    );
    if (!ok || _disposed || !await _audio.startDuplex() || _disposed) {
      if (ok && !_disposed) {
        _lastError ??= 'No se pudo iniciar el audio full-duplex del micrófono.';
      }
      await stop();
      return false;
    }

    _previousVisionToggle = VoiceAgentSystemTools.onToggleScreenVision;
    VoiceAgentSystemTools.onToggleScreenVision = setScreenVision;
    _micGate.warmUpFrontend();
    _micSub = _audio.micFrames.listen((frame) {
      if (_disposed || !isActive || _state == LiveVoiceState.reconnecting) return;
      micRms.value = frame.rms;
      final cleanPcm = _micGate.processForTransmit(
        frame,
        assistantSpeaking: _state == LiveVoiceState.speaking,
      );
      if (cleanPcm != null) _client.sendPcmChunk(cleanPcm);
    });
    return true;
  }

  /// Corta la locución en curso: silencia salida y descarta el audio residual del turno.
  Future<void> interrupt() async {
    if (!isActive) return;
    speakerRms.value = 0.0;
    _discardAudio = true; // V04: el servidor sigue generando; ignorar hasta su corte
    interruptedCount.value++;
    await _audio.flushOutput();
    _setState(LiveVoiceState.listening);
  }

  Future<void> stop() => _stopFuture ??= _runStop();

  Future<void> _runStop() async {
    try {
      _reconnector.cancel();
      if (VoiceAgentSystemTools.onToggleScreenVision == setScreenVision) {
        // V14: restaurar el callback de la sesión anterior en vez de dejarlo nulo.
        VoiceAgentSystemTools.onToggleScreenVision = _previousVisionToggle;
      }
      _previousVisionToggle = null;
      _vision.stop();
      _micGate.reset();
      await _micSub?.cancel();
      _micSub = null;
      await _wsSub?.cancel();
      _wsSub = null;
      await _audio.stopDuplex();
      await _client.close();
      if (!_disposed) {
        micRms.value = 0.0;
        speakerRms.value = 0.0;
        if (_state != LiveVoiceState.error) _setState(LiveVoiceState.idle);
      }
    } finally {
      _stopFuture = null;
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
        _vision.dispose();
        _micGate.dispose();
        micRms.dispose();
        speakerRms.dispose();
        interruptedCount.dispose();
        await _transcripts.close();
      }),
    );
    super.dispose();
  }
}
