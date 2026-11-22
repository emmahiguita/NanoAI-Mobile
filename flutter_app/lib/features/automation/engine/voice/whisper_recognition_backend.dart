// whisper_recognition_backend.dart — Backend STT 100% local con Whisper.cpp para VoiceSessionManager.
//
// QUÉ HACE:
// Implementa [SpeechRecognitionBackend] grabando audio real del micrófono mediante
// [NanoRuntimeApi.instance] (`startRecordingAudio` / `stopRecordingAudio`) y
// transcribiéndolo localmente con [WhisperSttService] sin depender de Internet ni Google.
//
// CÓMO FUNCIONA:
// Graba un segmento acotado (por defecto 6s, cancelable en cualquier momento vía `cancel()`),
// decodifica a WAV en background y devuelve la transcripción limpia al orquestador de voz.
//
// POR QUÉ:
// Conecta Whisper local al pipeline de [VoiceSessionManager] para privacidad total
// y operación offline en gama baja (< 100 líneas, SRP).
library;

import 'dart:async';
import 'dart:io';

import '../../../../core/services/nano_runtime_api.dart';
import '../../../../core/services/whisper_stt_service.dart';
import 'voice_runtime.dart';

class WhisperSpeechRecognitionBackend implements SpeechRecognitionBackend {
  WhisperSpeechRecognitionBackend({
    this.language = 'es',
    this.maxListenDuration = const Duration(seconds: 6),
    WhisperSttService? whisper,
  }) : _whisper = whisper ?? WhisperSttService.instance;

  final String language;
  final Duration maxListenDuration;
  final WhisperSttService _whisper;

  Completer<void>? _stopSignal;
  bool _cancelled = false;

  @override
  Future<String?> listen({String language = 'es-ES'}) async {
    _cancelled = false;
    final startedPath = await NanoRuntimeApi.instance.startRecordingAudio();
    if (startedPath == null || startedPath.isEmpty) return null;

    final signal = Completer<void>();
    _stopSignal = signal;
    try {
      await Future.any<void>([
        signal.future,
        Future<void>.delayed(maxListenDuration),
      ]);
      if (_cancelled) {
        await NanoRuntimeApi.instance.cancelRecordingAudio();
        return null;
      }
      final recordedPath = await NanoRuntimeApi.instance.stopRecordingAudio();
      if (recordedPath == null || recordedPath.isEmpty) return null;
      final audioFile = File(recordedPath);
      if (!await audioFile.exists()) return null;

      final shortLang = language.split(RegExp(r'[-_]')).first.toLowerCase();
      final text = await _whisper.transcribeAudio(
        audioFile: audioFile,
        language: shortLang.isEmpty ? this.language : shortLang,
      );
      if (await audioFile.exists()) {
        try {
          await audioFile.delete();
        } catch (_) {}
      }
      final clean = text?.trim() ?? '';
      return clean.isEmpty ? null : clean;
    } finally {
      _stopSignal = null;
    }
  }

  /// Detiene anticipadamente la captura para transcribir lo grabado hasta ahora.
  void finishListening() {
    final s = _stopSignal;
    if (s != null && !s.isCompleted) s.complete();
  }

  @override
  Future<void> cancel() async {
    _cancelled = true;
    finishListening();
    await NanoRuntimeApi.instance.cancelRecordingAudio();
  }
}
