/// A16 — implementaciones Android de los backends de voz (envuelven el canal
/// nativo `com.nanoai/speech`). DIP: el VoiceSessionManager solo ve interfaces.
library;

import 'dart:ui';

import 'package:nanoai/core/services/nano_runtime_api.dart';

import 'voice_runtime.dart';

/// STT vía SpeechRecognizer. La disponibilidad depende del motor de Android.
class AndroidSpeechRecognitionBackend implements SpeechRecognitionBackend {
  const AndroidSpeechRecognitionBackend();

  @override
  Future<String?> listen({String language = 'es-ES'}) {
    final device = PlatformDispatcher.instance.locale;
    final effective = language == 'es-ES' && device.languageCode == 'es'
        ? device.toLanguageTag()
        : language;
    return NanoRuntimeApi.instance.startVoiceRecognition(language: effective);
  }

  @override
  Future<void> cancel() => NanoRuntimeApi.instance.cancelVoiceRecognition();
}

/// TTS vía Android TextToSpeech (motor Google preferido, natural).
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
