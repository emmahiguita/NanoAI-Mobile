import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'runtime_channels.dart';
import 'speech_runtime_channel.dart';
import 'voice/live_audio_channel.dart';

/// Reconocimiento de voz (ASR), TTS y reproducción/grabación de audio (`com.nanoai/speech`).
///
/// QUÉ HACE:
/// Conecta Flutter con el motor nativo de captura de voz, síntesis TTS y conversión WAV.
///
/// CÓMO FUNCIONA:
/// Separa `finishVoiceRecognition()` (detener grabación y transcribir lo hablado) de
/// `cancelVoiceRecognition()` (abortar descartando audio), y filtra eventos de estado
/// fuera de `voicePartialStream` para nunca contaminar campos de texto con avisos UI.
mixin RuntimeSpeechMixin on RuntimeChannelSupport {
  static const _speech = SpeechRuntimeChannel();
  static const _speechMethod = MethodChannel(NanoRuntimeChannels.speech);

  Future<bool> requestRuntimePermissions();

  /// Reconocimiento de voz nativo o inicio de captura micrófono `waveIn` en Windows.
  Future<String?> startVoiceRecognition({
    String language = 'es-ES',
    List<String> biasingStrings = const [],
  }) async {
    final args = <String, dynamic>{
      'language': language,
      if (biasingStrings.isNotEmpty) 'biasingStrings': biasingStrings,
    };
    try {
      final text = await _speech.invokeMethod<String>('startListening', args);
      debugPrint('[runtime] startVoiceRecognition: texto=${text?.isNotEmpty == true}');
      return text;
    } on PlatformException catch (e) {
      if (e.code == 'mic_permission_denied' && await requestRuntimePermissions()) {
        try {
          return await _speech.invokeMethod<String>('startListening', args);
        } catch (_) {}
      }
      debugPrint('[runtime] startVoiceRecognition error: $e');
      return null;
    } catch (e) {
      debugPrint('[runtime] startVoiceRecognition error: $e');
      return null;
    }
  }

  /// Libera hilos y handles nativos de voz al cerrar NanoAI Windows.
  void shutdownDesktopSpeech() => _speech.shutdown();

  Future<bool> speak(String text) async {
    if (LiveAudioChannel.audioOutputMuted.value) return false;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      return await _speech.invokeMethod<bool>('speak', {'text': text}) == true;
    }
    return invokeBool(_speechMethod, 'speak', {'text': text});
  }

  Future<bool> speakAndWait(String text, {bool onlineVoice = false}) async {
    if (LiveAudioChannel.audioOutputMuted.value) return false;
    try {
      return await _speech.invokeMethod<bool>('speakAndWait', {
            'text': text,
            'onlineVoice': onlineVoice,
          }) ==
          true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> stopVoicePlayback() async {
    try {
      await _speech.invokeMethod<void>('stopSpeaking');
    } on PlatformException {
      debugPrint('[runtime] No se pudo detener la lectura.');
    } on MissingPluginException {
      debugPrint('[runtime] Canal de lectura no disponible.');
    }
  }

  static Stream<dynamic>? _sharedSpeechEvents;
  Stream<dynamic> get _speechEvents => _sharedSpeechEvents ??= _speech.events;

  /// Solo emite palabras realmente reconocidas (excluye mapas de estado o avisos UI).
  Stream<String> get voicePartialStream => _speechEvents
      .where((e) => e is String && e.trim() != 'Escuchando tu voz…')
      .cast<String>();

  /// Eventos de estado del motor nativo (ej. `speech_started`).
  Stream<String> get voiceStatusStream => _speechEvents
      .where((e) => e is Map && e['status'] is String)
      .map((e) => (e as Map)['status'] as String);

  Stream<double> get voiceRmsStream => _speechEvents
      .where((e) => e is num)
      .map((e) => (e as num).toDouble().clamp(0.0, 1.0));

  Future<bool> stopSpeech() async {
    try {
      await _speech.invokeMethod<void>('stop');
      return true;
    } catch (e) {
      debugPrint('[runtime] stopSpeech error: $e');
      return false;
    }
  }

  /// Detiene la captura actual conservando y transcribiendo todo el audio hablado hasta ahora.
  Future<void> finishVoiceRecognition() async {
    try {
      await _speech.invokeMethod<void>('finishListening');
    } catch (e) {
      debugPrint('[runtime] finishVoiceRecognition error: $e');
    }
  }

  /// Aborta la captura y descarta el audio en curso (al desmontar pantalla o cancelar sesión).
  Future<void> cancelVoiceRecognition() async {
    try {
      await _speech.invokeMethod<void>('cancel');
    } catch (e) {
      debugPrint('[runtime] cancelVoiceRecognition error: $e');
    }
  }

  Future<void> setVoiceSessionActive(bool active) async {
    try {
      await _speech.invokeMethod<void>('setVoiceSessionActive', {'active': active});
    } catch (_) {}
  }

  Future<bool> launchAndroidPackage(String packageName) =>
      defaultTargetPlatform == TargetPlatform.android
          ? invokeBool(_speechMethod, 'launchAndroidPackage', {
              'packageName': packageName,
            })
          : Future<bool>.value(false);

  Future<bool> isSpeechActive() async {
    try {
      return await _speech.invokeMethod<bool>('isSpeaking') == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> playAudioFile(String path) async =>
      await _speech.invokeMethod<bool>('playAudioFile', {'path': path}) == true;

  Future<bool> stopAudioFile() async =>
      await _speech.invokeMethod<bool>('stopAudioFile') == true;

  Future<int> getAudioDuration(String path) async {
    try {
      return await _speech.invokeMethod<int>('getAudioDuration', {'path': path}) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<String?> convertAudioToWav(String inputPath, {String? outputPath}) async {
    try {
      final out = outputPath ?? '${inputPath}_converted.wav';
      return await _speech.invokeMethod<String>('convertAudioToWav', {
        'inputPath': inputPath,
        'outputPath': out,
      });
    } catch (e) {
      debugPrint('[runtime] convertAudioToWav error: $e');
      return null;
    }
  }

  Future<String?> startRecordingAudio() async {
    try {
      return await _speech.invokeMethod<String>('startRecordingAudio');
    } catch (e) {
      debugPrint('[runtime] startRecordingAudio error: $e');
      return null;
    }
  }

  Future<String?> stopRecordingAudio() async {
    try {
      return await _speech.invokeMethod<String>('stopRecordingAudio');
    } catch (e) {
      debugPrint('[runtime] stopRecordingAudio error: $e');
      return null;
    }
  }

  Future<bool> cancelRecordingAudio() async =>
      await _speech.invokeMethod<bool>('cancelRecordingAudio') == true;
}
