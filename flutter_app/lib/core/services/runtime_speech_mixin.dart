import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'runtime_channels.dart';

/// Reconocimiento de voz (ASR), TTS y reproducción/grabación de audio (`com.nanoai/speech`).
mixin RuntimeSpeechMixin on RuntimeChannelSupport {
  static const _speech = MethodChannel(NanoRuntimeChannels.speech);
  static const _speechPartial = EventChannel('com.nanoai/speech_partial');

  Future<bool> requestRuntimePermissions();

  /// Reconocimiento de voz del sistema Android. Reintenta una vez si se concede permiso.
  Future<String?> startVoiceRecognition({String language = 'es-ES'}) async {
    try {
      final text = await _speech.invokeMethod<String>('startListening', {
        'language': language,
      });
      debugPrint(
        '[runtime] startVoiceRecognition: texto=${text?.isNotEmpty == true}',
      );
      return text;
    } on PlatformException catch (e) {
      if (e.code == 'mic_permission_denied') {
        final granted = await requestRuntimePermissions();
        if (granted) {
          try {
            return await _speech.invokeMethod<String>('startListening', {
              'language': language,
            });
          } catch (e2) {
            debugPrint('[runtime] startVoiceRecognition reintento error: $e2');
            return null;
          }
        }
        debugPrint('[runtime] startVoiceRecognition: micrófono denegado');
        return null;
      }
      debugPrint('[runtime] startVoiceRecognition error: $e');
      return null;
    } catch (e) {
      debugPrint('[runtime] startVoiceRecognition error: $e');
      return null;
    }
  }

  Future<bool> speak(String text) => invokeBool(_speech, 'speak', {'text': text});

  Future<bool> speakAndWait(String text, {bool onlineVoice = false}) async {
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

  Stream<String> get voicePartialStream => _speechPartial
      .receiveBroadcastStream()
      .where((e) => e is String)
      .cast<String>();

  Future<bool> stopSpeech() async {
    try {
      await _speech.invokeMethod<void>('stop');
      return true;
    } catch (e) {
      debugPrint('[runtime] stopSpeech error: $e');
      return false;
    }
  }

  Future<void> cancelVoiceRecognition() async {
    try {
      await _speech.invokeMethod<void>('cancel');
    } catch (e) {
      debugPrint('[runtime] cancelVoiceRecognition error: $e');
    }
  }

  Future<bool> isSpeechActive() async {
    try {
      return await _speech.invokeMethod<bool>('isSpeaking') == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> playAudioFile(String path) =>
      invokeBool(_speech, 'playAudioFile', {'path': path});

  Future<bool> stopAudioFile() => invokeBool(_speech, 'stopAudioFile');

  Future<int> getAudioDuration(String path) async {
    try {
      return await _speech.invokeMethod<int>('getAudioDuration', {
            'path': path,
          }) ??
          0;
    } catch (_) {
      return 0;
    }
  }

  Future<String?> convertAudioToWav(
    String inputPath, {
    String? outputPath,
  }) async {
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

  Future<bool> cancelRecordingAudio() =>
      invokeBool(_speech, 'cancelRecordingAudio');
}
