import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/settings_provider.dart';
import '../../../core/services/api_provider_models.dart';
import '../../../core/services/api_provider_settings_store.dart';
import '../../../core/services/nano_runtime_api.dart';
import '../../../core/services/voice/live_voice_factory.dart';
import '../../../core/services/voice/live_voice_session.dart';
import '../../../core/services/voice/nano_pcm_wav_encoder.dart';
import '../../../core/services/voice/omnivoice_client.dart';
import '../../automation/application/automation_feedback_presenter.dart';
import '../../automation/engine/voice/conversation/conversational_world_state.dart';
import '../../automation/engine/voice/conversation/grounding_resolver.dart';
import '../../automation/engine/voice/omnivoice_synthesis_backend.dart';
import '../../automation/engine/voice/openai_speech_synthesis_backend.dart';
import '../../automation/engine/voice/sherpa_tts_synthesis_backend.dart';
import '../../automation/engine/voice/voice_backends.dart';
import '../../automation/engine/voice/voice_runtime.dart';

part 'chat_voice_live.part.dart';
part 'chat_voice_live_helpers.part.dart';

/// Coordina la sesión de voz, grounding de conversación y TTS/STT.
class ChatVoiceCoordinator {
  final Ref _ref;
  final SpeechRecognitionBackend _recognition;
  final SpeechSynthesisBackend _synthesis;
  final bool _ownsVoiceSession;
  VoiceSessionManager? _voiceSessionCache;
  LiveVoiceSession? _liveSession;
  OmniVoiceSynthesisBackend? _activeOmniBackend;
  OpenAiSpeechSynthesisBackend? _activeOpenAiSpeech;
  final ValueNotifier<double> liveAudioLevel = ValueNotifier<double>(0.0);
  final ValueNotifier<String> liveStatusText = ValueNotifier<String>('');
  bool _voiceConversationActive = false;
  bool _voiceConversationRunning = false;
  final _conversationOwner = Object();

  ChatVoiceCoordinator(
    Ref ref, {
    SpeechRecognitionBackend? recognition,
    SpeechSynthesisBackend? synthesis,
    VoiceSessionManager? voiceSession,
  }) : _ref = ref,
       _recognition = recognition ?? const AndroidSpeechRecognitionBackend(),
       _synthesis = synthesis ?? _buildDefaultSynthesis(ref),
       _voiceSessionCache = voiceSession,
       _ownsVoiceSession = voiceSession == null;

  static SpeechSynthesisBackend _buildDefaultSynthesis(Ref ref) {
    final android = AndroidSpeechSynthesisBackend();
    return SherpaTtsSynthesisBackend(fallback: android);
  }

  bool get isVoiceConversationActive => _voiceConversationActive;

  VoiceSessionManager get voiceSession =>
      _voiceSessionCache ??= VoiceSessionManager(
        recognition: _recognition,
        synthesis: _synthesis,
        resolveGoal: resolveVoiceGoal,
      );

  /// Resuelve pronombres y puebla el world state antes de ejecutar la orden de voz.
  Future<String> resolveVoiceGoal(String transcript) async {
    final session = voiceSession;
    final target = extractExplicitTarget(transcript);
    if (target != null && target.isNotEmpty) {
      session.world.remember(
        target,
        ResolvedReference(
          entity: target,
          source: ReferenceSource.explicit,
          confidence: 1.0,
          evidence: 'utterance',
          timestamp: DateTime.now(),
        ),
      );
      session.world.setActive(person: target);
    } else {
      final sender = await latestNotificationSender();
      if (sender != null && sender.isNotEmpty) {
        session.world.setActive(person: sender);
        session.world.remember(
          sender,
          ResolvedReference(
            entity: sender,
            source: ReferenceSource.notification,
            confidence: 0.85,
            evidence: 'notification sender',
            timestamp: DateTime.now(),
          ),
        );
      }
    }
    return const TranscriptResolver().resolveTranscript(
      transcript,
      session.world,
    );
  }

  String? extractExplicitTarget(String transcript) {
    final m = RegExp(
      r'\ba\s+([A-Za-zÁÉÍÓÚÑáéíóúñ]{2,})',
    ).firstMatch(transcript);
    return m?.group(1);
  }

  /// Sender de la notificación activa más reciente para grounding.
  Future<String?> latestNotificationSender() async {
    try {
      final rows = await NanoRuntimeApi.instance.listActiveNotifications();
      for (final raw in rows) {
        if (raw is Map && raw['sender'] is String) {
          final s = (raw['sender'] as String).trim();
          if (s.isNotEmpty) return s;
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Habla la respuesta si la voz está habilitada.
  Future<void> speakText(String text) async {
    if (!_ref.read(settingsProvider).voiceEnabled) return;
    await speakMessageNow(text);
  }

  /// Reproduce un mensaje de chat bajo demanda usando la voz neural offline o fallback.
  Future<void> speakMessageNow(String text) async {
    if (text.trim().isNotEmpty) {
      await voiceSession.respond(automationSpokenReason(text));
    }
  }

  /// Inicia conversación continua: intenta Gemini Live full-duplex y cae a turnos.
  Future<bool> startVoiceConversation({
    required Future<String?> Function(String transcript) onTranscriptReady,
    required bool Function() isMounted,
    void Function(String text, {required bool isUser})? onLiveTranscript,
  }) async {
    if (_voiceConversationRunning) return false;
    _voiceConversationRunning = true;
    _voiceConversationActive = true;
    return _runCoordinatorConversation(
      onTranscriptReady: onTranscriptReady,
      isMounted: isMounted,
      onLiveTranscript: onLiveTranscript,
    );
  }

  /// Detiene el modo conversación continua.
  void stopVoiceConversation() {
    unawaited(_liveSession?.stop());
    unawaited(_activeOmniBackend?.stop());
    unawaited(_activeOpenAiSpeech?.stop());
    if (!_voiceConversationActive) return;
    _voiceConversationActive = false;
    unawaited(voiceSession.stop(owner: _conversationOwner));
  }

  Future<void> dispose() async {
    _voiceConversationActive = false;
    await _activeOmniBackend?.stop();
    _activeOmniBackend = null;
    await _activeOpenAiSpeech?.stop();
    _activeOpenAiSpeech = null;
    if (_ownsVoiceSession) {
      if (_synthesis is SherpaTtsSynthesisBackend) {
        _synthesis.dispose();
      }
      final session = _voiceSessionCache;
      _voiceSessionCache = null;
      if (session != null) {
        await session.dispose();
      }
    }
    _liveSession?.dispose();
    _liveSession = null;
    liveAudioLevel.dispose();
    liveStatusText.dispose();
  }
}
