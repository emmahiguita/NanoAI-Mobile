import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/services/voice/live_audio_channel.dart';
import '../../../../core/services/voice/omnivoice_client.dart';
import '../../../../core/services/voice/spoken_text_cleaner.dart';
import 'voice_runtime.dart';

/// Backend de síntesis TTS vía servidor local OmniVoice (`/ws/tts` PCM 24kHz)
/// con fallback transparente al motor [fallback] cuando OmniVoice no responde.
class OmniVoiceSynthesisBackend
    implements SpeechSynthesisBackend, CompletedSpeechSynthesisBackend {
  OmniVoiceSynthesisBackend({
    required this.client,
    required this.profileIdProvider,
    required SpeechSynthesisBackend fallback,
    LiveAudioChannel? audio,
    this.rmsOut,
  }) : _fallback = fallback,
       _audio = audio ?? LiveAudioChannel();

  final OmniVoiceClient client;
  final String? Function() profileIdProvider;
  final SpeechSynthesisBackend _fallback;
  final LiveAudioChannel _audio;
  final ValueNotifier<double>? rmsOut;

  bool _speaking = false;
  bool _cancelled = false;

  @override
  Future<bool> speak(String text) => speakAndWait(text, onlineVoice: true);

  @override
  Future<bool> speakAndWait(String text, {bool onlineVoice = false}) async {
    final cleanText = SpokenTextCleaner.clean(text);
    if (cleanText.isEmpty) return false;
    final profileId = profileIdProvider();
    if (profileId == null || profileId.isEmpty) {
      return _speakFallback(cleanText, onlineVoice: onlineVoice);
    }
    _cancelled = false;
    _speaking = true;
    var wroteAny = false;
    var openedAudio = false;
    var totalPcmBytes = 0;
    final playbackClock = Stopwatch();
    try {
      await for (final chunk in client.streamSpeak(
        text: cleanText,
        profileId: profileId,
      )) {
        if (_cancelled) return false;
        if (!openedAudio) {
          openedAudio = await _audio.startDuplex(captureMic: false);
          if (!openedAudio) break;
          playbackClock.start();
        }
        wroteAny = true;
        totalPcmBytes += chunk.length;
        rmsOut?.value = LiveAudioChannel.normalizedPcmRms(chunk);
        await _audio.writePcm(chunk);
      }
      if (wroteAny && !_cancelled) {
        // Espera el drenado real del AudioTrack (PCM16 mono 24 kHz = 48,000 B/s)
        // en cortes cancelables de 50 ms para no truncar respuestas largas.
        final expectedMs = (totalPcmBytes * 1000) ~/ 48000;
        final remainingMs = (expectedMs - playbackClock.elapsedMilliseconds + 150)
            .clamp(120, 30000);
        final deadline = DateTime.now().add(Duration(milliseconds: remainingMs));
        while (!_cancelled && DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        return !_cancelled;
      }
    } catch (e) {
      debugPrint('[omnivoice] stream fallback: $e');
    } finally {
      _speaking = false;
      rmsOut?.value = 0.0;
      if (openedAudio) await _audio.stopDuplex();
    }
    if (_cancelled) return false;
    return _speakFallback(text, onlineVoice: onlineVoice);
  }

  Future<bool> _speakFallback(String text, {required bool onlineVoice}) async {
    final fb = _fallback;
    if (fb is CompletedSpeechSynthesisBackend) {
      return (fb as CompletedSpeechSynthesisBackend).speakAndWait(
        text,
        onlineVoice: onlineVoice,
      );
    }
    return fb.speak(text);
  }

  @override
  Future<void> stop() async {
    _cancelled = true;
    _speaking = false;
    rmsOut?.value = 0.0;
    await _audio.flushOutput();
    await _audio.stopDuplex();
    await _fallback.stop();
  }

  @override
  Future<bool> isSpeaking() async => _speaking || await _fallback.isSpeaking();

  /// Libera el cliente HTTP subyacente del backend OmniVoice.
  void close() => client.close();
}
