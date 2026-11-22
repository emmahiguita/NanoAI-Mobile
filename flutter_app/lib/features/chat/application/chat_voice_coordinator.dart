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
import '../../../core/services/voice/omnivoice_client.dart';
import '../../automation/application/automation_feedback_presenter.dart';
import '../../automation/engine/voice/conversation/conversational_world_state.dart';
import '../../automation/engine/voice/conversation/grounding_resolver.dart';
import '../../automation/engine/voice/omnivoice_synthesis_backend.dart';
import '../../automation/engine/voice/voice_backends.dart';
import '../../automation/engine/voice/voice_runtime.dart';

part 'chat_voice_live.part.dart';

/// Coordina la sesión de voz, grounding de conversación y TTS/STT.
class ChatVoiceCoordinator {
  final Ref _ref;
  final SpeechRecognitionBackend _recognition;
  final SpeechSynthesisBackend _synthesis;
  VoiceSessionManager? _voiceSessionCache;
  LiveVoiceSession? _liveSession;
  OmniVoiceSynthesisBackend? _activeOmniBackend;
  final ValueNotifier<double> liveAudioLevel = ValueNotifier<double>(0.0);
  final ValueNotifier<String> liveStatusText = ValueNotifier<String>('');
  final ValueNotifier<List<({bool isUser, String text})>> liveTranscriptHistory =
      ValueNotifier<List<({bool isUser, String text})>>(const []);
  bool _voiceConversationActive = false;
  bool _voiceConversationRunning = false;
  final _conversationOwner = Object();

  ChatVoiceCoordinator(
    Ref ref, {
    SpeechRecognitionBackend? recognition,
    SpeechSynthesisBackend? synthesis,
  }) : _ref = ref,
       _recognition = recognition ?? const AndroidSpeechRecognitionBackend(),
       _synthesis =
           synthesis ??
           AndroidSpeechSynthesisBackend(
             enabled: () => ref.read(settingsProvider).voiceEnabled,
           );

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
    if (text.trim().isNotEmpty) {
      await voiceSession.respond(automationSpokenReason(text));
    }
  }

  /// Inicia conversación continua: intenta Gemini Live full-duplex y cae a turnos.
  Future<bool> startVoiceConversation({
    required Future<String?> Function(String transcript) onTranscriptReady,
    required bool Function() isMounted,
  }) async {
    if (_voiceConversationRunning) return false;
    _voiceConversationRunning = true;
    _voiceConversationActive = true;
    return _runCoordinatorConversation(
      onTranscriptReady: onTranscriptReady,
      isMounted: isMounted,
    );
  }

  /// Detiene el modo conversación continua (Live, OmniVoice o TTS por turnos).
  void stopVoiceConversation() {
    unawaited(_liveSession?.stop());
    unawaited(_activeOmniBackend?.stop());
    if (!_voiceConversationActive) return;
    _voiceConversationActive = false;
    unawaited(voiceSession.stop(owner: _conversationOwner));
  }

  Future<void> dispose() async {
    _voiceConversationActive = false;
    final omni = _activeOmniBackend;
    _activeOmniBackend = null;
    if (omni != null) {
      await omni.stop();
      omni.close();
    }
    _liveSession?.dispose();
    _liveSession = null;
    liveAudioLevel.dispose();
    liveStatusText.dispose();
    liveTranscriptHistory.dispose();
    final session = _voiceSessionCache;
    _voiceSessionCache = null;
    if (session != null) {
      await session.dispose();
    }
  }
}
