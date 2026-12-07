import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../../core/services/api_provider_models.dart';
import '../../../../core/services/api_provider_settings_store.dart';
import '../../../../core/services/nano_runtime_api.dart';
import '../../../../core/services/voice/live_audio_channel.dart';
import '../../../../core/services/voice/live_voice_factory.dart';
import '../../../../core/services/voice/live_voice_session.dart';
import '../../../../core/services/voice/nano_pcm_wav_encoder.dart';
import '../../../chat/application/chat_voice_action_interceptor.dart';
import '../../../chat/nano_everywhere/nano_voice_command_classifier.dart';
import '../../domain/automation_result.dart';
import '../../engine/perception/current_situation.dart';
import '../../engine/voice/openai_speech_synthesis_backend.dart';
import '../../engine/voice/sherpa_tts_synthesis_backend.dart';
import '../../engine/voice/voice_backends.dart';
import '../../engine/voice/voice_runtime.dart';
import 'automation_dashboard_runner.dart';
import 'automation_dashboard_voice.dart';

part 'automation_dashboard_live_voice.part.dart';

/// Controlador de voz del dashboard de Inicio (módulo Automatización).
///
/// QUÉ HACE: activa y detiene el modo voz en vivo directamente en Inicio
/// (Gemini Live full-duplex o bucle continuo por turnos con orquestador).
/// CÓMO FUNCIONA: notifica el estado inmediato a la UI (`onFeedback`,
/// `liveStatusText`, `liveAudioLevel`) sin navegar a `/chat`.
/// POR QUÉ EXISTE: permite operar todo Nano por voz desde Inicio (< 160 líneas).
class AutomationVoiceController {
  AutomationVoiceController({
    required this.voiceSession,
    required this.isRunning,
    required this.isSensing,
    required this.onFeedback,
  });

  final VoiceSessionManager voiceSession;
  final ValueGetter<bool> isRunning, isSensing;
  final ValueChanged<String?> onFeedback;
  final Object _owner = Object();
  final ValueNotifier<double> liveAudioLevel = ValueNotifier<double>(0.0);
  final ValueNotifier<String> liveStatusText = ValueNotifier<String>('');

  LiveVoiceSession? _liveSession;
  OpenAiSpeechSynthesisBackend? _openAiSpeech;
  SherpaTtsSynthesisBackend? _sherpaTts;
  bool conversationActive = false, _capturing = false, _disposed = false;
  int _generation = 0;

  /// Invalida callbacks al cerrar; libera solo captura/locución propias.
  void dispose() {
    _disposed = true;
    _generation++;
    conversationActive = false;
    unawaited(_release());
    liveAudioLevel.dispose();
    liveStatusText.dispose();
  }

  bool _current(int generation) =>
      !_disposed && generation == _generation && voiceSession.isOwnedBy(_owner);

  bool _active(int generation) =>
      !_disposed && conversationActive && generation == _generation;

  /// Libera sesiones de voz activas de este controlador sin cerrar el global.
  Future<void> _release() async {
    await _liveSession?.stop();
    await _openAiSpeech?.stop();
    _sherpaTts?.dispose();
    _sherpaTts = null;
    if (!voiceSession.isOwnedBy(_owner)) return;
    try {
      await voiceSession.stop(owner: _owner);
    } on Object {
      // El recognizer nativo tiene su propio timeout defensivo.
    }
  }

  /// Captura una sola orden explícita y conserva su dueño hasta completarla.
  Future<void> activateVoice({
    required Future<void> Function(String goal) onGoalRecognized,
  }) async {
    if (_disposed ||
        _capturing ||
        conversationActive ||
        isRunning() ||
        isSensing()) {
      return;
    }
    final generation = ++_generation;
    _capturing = true;
    onFeedback('Escuchando una orden…');
    try {
      final turn = await voiceSession.pushToTalk(owner: _owner);
      if (!_current(generation) || turn == null) return;
      final goal = (turn.resolvedGoal ?? turn.transcript).trim();
      if (goal.isEmpty) return;
      onFeedback('Orden reconocida · ejecutando');
      await onGoalRecognized(goal);
    } on Object {
      if (_current(generation)) {
        onFeedback('No fue posible completar la captura de voz.');
      }
    } finally {
      if (generation == _generation) _capturing = false;
      await _release();
    }
  }

  /// Activa o detiene la conversación de voz en vivo directamente en Inicio.
  Future<void> activateConversation({
    required Future<dynamic> Function(String transcript) onTurn,
  }) async {
    if (_disposed) return;
    if (conversationActive) {
      conversationActive = false;
      _generation++;
      liveStatusText.value = '';
      liveAudioLevel.value = 0.0;
      onFeedback('Conversación detenida.');
      await _release();
      return;
    }
    if (_capturing || isRunning() || isSensing()) return;
    conversationActive = true;
    final generation = ++_generation;
    liveStatusText.value = 'Iniciando voz…';
    onFeedback('Iniciando voz…');
    try {
      final ranLive = await _tryStartFullDuplex(generation);
      if (!ranLive && _active(generation)) {
        await _runTurnBasedConversation(generation, onTurn: onTurn);
      }
    } on Object catch (e, st) {
      debugPrint('[voice-dash] activateConversation error: $e\n$st');
      if (_active(generation)) {
        liveStatusText.value = 'La conversación de voz se detuvo.';
        onFeedback('La conversación de voz se detuvo.');
      }
    } finally {
      if (!_disposed && generation == _generation) {
        conversationActive = false;
        liveAudioLevel.value = 0.0;
        liveStatusText.value = '';
        onFeedback(null);
      }
      await _release();
    }
  }

  /// Una lectura tardía de pantalla no publica estado después de desmontar.
  Future<void> observeScreen({
    required Future<CurrentSituation?> Function() situationSource,
  }) async {
    if (_disposed || isRunning() || isSensing()) return;
    final generation = _generation;
    onFeedback('Observando la pantalla…');
    try {
      final situation = await situationSource();
      if (_disposed || generation != _generation) return;
      onFeedback(
        situation == null
            ? 'Sin lectura de pantalla · comprueba Accesibilidad.'
            : AutomationVoiceHandler.describeSituation(situation),
      );
    } on Object {
      if (!_disposed && generation == _generation) {
        onFeedback('Lectura de pantalla no disponible.');
      }
    }
  }
}
