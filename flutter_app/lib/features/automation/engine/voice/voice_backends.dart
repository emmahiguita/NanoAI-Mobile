/// Backends de reconocimiento híbrido (Cloud ASR + Whisper base offline + Rescate) y TTS.
///
/// QUÉ HACE:
/// Enruta la escucha por turnos a [NanoHybridSttService] con **una única captura de micrófono**
/// por intervención, soportando desde palabras breves hasta párrafos extensos sin cortes.
///
/// CÓMO FUNCIONA:
/// Captura el audio completo vía VAD nativo con pre-roll de 600ms, transcribe con precisión
/// profesional (Cloud ASR si está autorizado y conectado, o Whisper `base` `int8` 100% local)
/// y aplica corrección fonética contextual únicamente sobre contactos reales.
///
/// POR QUÉ EXISTE:
/// Elimina el bug de abrir múltiples micrófonos en serie tras un fallo OEM (< 95 líneas).
library;

import 'dart:ui';

import 'package:nanoai/core/services/nano_runtime_api.dart';
import 'package:nanoai/core/services/voice/nano_hybrid_stt_service.dart';

import 'orchestration/voice_action_orchestrator.dart';
import 'orchestration/voice_transcript_rescorer.dart';
import 'voice_runtime.dart';

/// STT híbrido de captura única sin pérdida de frases ni cortes de 3–15s.
class AndroidSpeechRecognitionBackend implements SpeechRecognitionBackend {
  const AndroidSpeechRecognitionBackend();

  @override
  Future<String?> listen({String language = 'es-ES'}) async {
    final device = PlatformDispatcher.instance.locale;
    final effective = language == 'es-ES' && device.languageCode == 'es'
        ? device.toLanguageTag()
        : language;
    final contacts = VoiceActionOrchestrator.shared.cachedContactNames;
    final hints = VoiceTranscriptRescorer.buildBiasingHints(
      contactNames: contacts,
    );
    return NanoHybridSttService.instance.captureAndTranscribe(
      language: effective,
      biasingHints: hints,
      knownContacts: contacts,
    );
  }

  @override
  Future<void> cancel() => NanoRuntimeApi.instance.cancelVoiceRecognition();
}

/// TTS vía Android TextToSpeech (voz neural HD de Google cuando hay red).
class AndroidSpeechSynthesisBackend
    implements SpeechSynthesisBackend, CompletedSpeechSynthesisBackend {
  AndroidSpeechSynthesisBackend({bool Function()? enabled})
    : _enabled = enabled ?? _alwaysEnabled;

  final bool Function() _enabled;

  static bool _alwaysEnabled() => true;

  @override
  Future<bool> speak(String text) async {
    if (!_enabled()) return false;
    return NanoRuntimeApi.instance.speak(text);
  }

  @override
  Future<bool> speakAndWait(String text, {bool onlineVoice = false}) async {
    if (!_enabled()) return false;
    return NanoRuntimeApi.instance.speakAndWait(text, onlineVoice: onlineVoice);
  }

  @override
  Future<void> stop() async {
    await NanoRuntimeApi.instance.stopVoicePlayback();
  }

  @override
  Future<bool> isSpeaking() async => NanoRuntimeApi.instance.isSpeechActive();
}
