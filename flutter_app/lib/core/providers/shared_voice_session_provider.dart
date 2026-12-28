/// Sesión de voz compartida y estable a nivel de aplicación (Riverpod).
///
/// QUÉ HACE: provee una única instancia viva de [VoiceSessionManager] para Inicio
/// (`AutomationDashboard`), Chat IA (`ChatVoiceCoordinator`) y el Búho flotante
/// (`NanoFloatingWrapper`).
/// CÓMO FUNCIONA: no observa `agentDispatcherProvider` ni `chatProvider`, por lo
/// que las reconstrucciones de proveedores de herramientas/MCP jamás desechan
/// (`dispose`) la sesión de voz en uso ni dejan referencias zombi en Inicio.
/// POR QUÉ EXISTE: corrige el bug real observado en OPPO A79 donde el icono de
/// micrófono en Inicio moría en 7 ms con `[voice-dash] break: active=true owned=false`.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/automation/engine/voice/conversation/conversational_world_state.dart';
import '../../features/automation/engine/voice/conversation/grounding_resolver.dart';
import '../../features/automation/engine/voice/sherpa_tts_synthesis_backend.dart';
import '../../features/automation/engine/voice/voice_backends.dart';
import '../../features/automation/engine/voice/voice_runtime.dart';
import '../services/nano_runtime_api.dart';

/// Resuelve pronombres usando el remitente de la notificación más reciente.
Future<String> _resolveSharedGoal(
  VoiceSessionManager session,
  String transcript,
) async {
  final target = RegExp(
    r'\ba\s+([A-Za-zÁÉÍÓÚÑáéíóúñ]{2,})',
  ).firstMatch(transcript)?.group(1);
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
    try {
      final rows = await NanoRuntimeApi.instance.listActiveNotifications();
      for (final raw in rows) {
        if (raw is Map && raw['sender'] is String) {
          final sender = (raw['sender'] as String).trim();
          if (sender.isNotEmpty) {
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
            break;
          }
        }
      }
    } catch (_) {}
  }
  return const TranscriptResolver().resolveTranscript(transcript, session.world);
}

/// Instancia estable de [VoiceSessionManager] compartida en toda la app.
final Provider<VoiceSessionManager> sharedVoiceSessionProvider =
    Provider<VoiceSessionManager>((ref) {
      final synthesis = SherpaTtsSynthesisBackend(
        fallback: AndroidSpeechSynthesisBackend(),
      );
      late final VoiceSessionManager session;
      session = VoiceSessionManager(
        recognition: const AndroidSpeechRecognitionBackend(),
        synthesis: synthesis,
        resolveGoal: (transcript) => _resolveSharedGoal(session, transcript),
      );
      ref.onDispose(() {
        synthesis.dispose();
        unawaited(session.dispose());
      });
      return session;
    });
