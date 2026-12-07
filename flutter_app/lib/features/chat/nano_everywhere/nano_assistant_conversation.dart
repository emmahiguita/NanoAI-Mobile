import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/services/api_provider_models.dart';
import '../../../core/services/api_provider_settings_store.dart';
import '../../../core/services/nano_runtime_api.dart';
import '../../../core/services/voice/live_audio_channel.dart';
import '../../../core/services/voice/live_voice_factory.dart';
import '../../../core/services/voice/live_voice_session.dart';
import '../../../core/services/voice/nano_pcm_wav_encoder.dart';
import '../../../core/services/voice/omnivoice_client.dart';
import '../../automation/engine/voice/omnivoice_synthesis_backend.dart';
import '../../automation/engine/voice/openai_speech_synthesis_backend.dart';
import '../../automation/engine/voice/sherpa_tts_synthesis_backend.dart';
import '../../automation/engine/voice/voice_backends.dart';
import '../../automation/engine/voice/voice_runtime.dart';
import 'nano_ai_controller.dart';
import 'nano_ai_models.dart';
import 'nano_turn_receipt.dart';
import 'nano_voice_command_classifier.dart';
import 'nano_voice_preference.dart';
import 'omnivoice_preference.dart';

part 'nano_assistant_live.part.dart';
part 'nano_assistant_tts.part.dart';

enum NanoVoiceConversationPhase { idle, listening, thinking, speaking }

/// Conversación explícita del Búho con transcripción parcial en tiempo real.
/// Mantiene bucle continuo escuchar -> pensar -> hablar -> volver a escuchar.
class NanoAssistantConversation extends ChangeNotifier {
  NanoAssistantConversation(this.current, VoiceSessionManager? session)
    : _ownsSession = session == null,
      _session =
          session ??
          VoiceSessionManager(
            recognition: const AndroidSpeechRecognitionBackend(),
            synthesis: AndroidSpeechSynthesisBackend(),
            resolveGoal: (_) async => null,
          ) {
    voicePreference.addListener(notifyListeners);
    omniVoice.addListener(notifyListeners);
  }

  final NanoAiController Function() current;
  final VoiceSessionManager _session;
  final bool _ownsSession;
  final voicePreference = NanoVoicePreference();
  final omniVoice = OmniVoicePreference();
  final _owner = Object();
  NanoAiController? _controller;
  bool _active = false, _disposed = false;
  String? lastTranscript;
  Future<void>? _interruption;
  LiveVoiceSession? _liveSession;
  OmniVoiceClient? _omniClient;
  String? _omniClientUrl;
  OmniVoiceSynthesisBackend? _omniSynthesis;
  OpenAiSpeechSynthesisBackend? _openAiSpeech;
  SherpaTtsSynthesisBackend? _sherpaTts;
  final ValueNotifier<double> liveAudioLevel = ValueNotifier<double>(0.0);
  NanoVoiceConversationPhase phase = NanoVoiceConversationPhase.idle;

  bool get isActive => _active;
  bool get isFinishing => !_active && _controller != null;

  /// Un bucle posee escucha, consulta y respuesta hasta finalizar o cancelar.
  Future<void> start() async {
    if (_disposed || _controller != null) return;
    final controller = current();
    if (controller.isDisposed || controller.isBusy) return;
    final provider = controller.providers
        .where((p) => p.supportsProgrammaticQuery)
        .firstOrNull;
    _controller = controller;
    _active = true;
    lastTranscript = null;
    StreamSubscription<String>? partialSub;
    try {
      if (await _tryStartFullDuplex(controller)) return;
      await _runTurnBasedLoop(controller, provider, (s) => partialSub = s);
    } on Object {
      if (_current(controller)) {
        controller.reportStatus('La conversación se interrumpió.');
      }
    } finally {
      await partialSub?.cancel();
      await _session.stop(owner: _owner);
      if (!controller.isDisposed &&
          controller.activity == NanoActivity.listening) {
        controller.setListening(false);
      }
      _active = false;
      _controller = null;
      _interruption = null;
      _setPhase(NanoVoiceConversationPhase.idle);
    }
  }

  /// Si Nano está hablando, corta ese audio y el bucle vuelve a escuchar.
  Future<void> interrupt() async {
    final live = _liveSession;
    if (live != null && live.isActive) {
      await live.interrupt();
      return;
    }
    if (!_active ||
        phase != NanoVoiceConversationPhase.speaking ||
        _interruption != null) {
      return;
    }
    final omni = _omniSynthesis;
    if (omni != null && await omni.isSpeaking()) {
      final stopping = omni.stop();
      _interruption = stopping;
      await stopping;
      return;
    }
    if (!_session.isOwnedBy(_owner)) return;
    final stopping = _session.stop(owner: _owner);
    _interruption = stopping;
    await stopping;
  }

  /// Invalida primero el turno, cancela el modelo propio y libera el micrófono.
  Future<void> stop() async {
    if (!_active) return;
    _active = false;
    lastTranscript = null;
    final controller = _controller;
    if (controller != null && !controller.isDisposed) {
      controller.cancelVoiceQuery(_owner);
      if (controller.activity == NanoActivity.listening) controller.setListening(false);
      controller.reportStatus('Conversación por voz detenida.');
    }
    _setPhase(NanoVoiceConversationPhase.idle);
    await _liveSession?.stop();
    await _omniSynthesis?.stop();
    await _openAiSpeech?.stop();
    await _sherpaTts?.stop();
    await _session.stop(owner: _owner);
  }

  bool _current(NanoAiController c) =>
      !_disposed && _active && !c.isDisposed && identical(current(), c);

  void _setPhase(NanoVoiceConversationPhase next) {
    phase = next;
    if (!_disposed) notifyListeners();
  }

  static String _short(String v) => v.length > 700 ? v.substring(0, 700) : v;

  @override
  void dispose() {
    _disposed = true;
    liveAudioLevel.dispose();
    voicePreference.dispose();
    omniVoice.dispose();
    _omniClient?.dispose();
    _omniClient = null;
    _sherpaTts?.dispose();
    _sherpaTts = null;
    unawaited(stop().whenComplete(() async => _ownsSession ? _session.dispose() : null));
    super.dispose();
  }
}
