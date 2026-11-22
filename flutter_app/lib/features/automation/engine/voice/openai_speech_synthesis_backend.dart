// openai_speech_synthesis_backend.dart — Voz neural natural vía OpenAI Audio Speech PCM.
//
// QUÉ HACE:
// Sintetiza respuestas habladas con voz neural natural (`tts-1` / `gpt-4o-mini-tts`)
// en formato PCM 24 kHz 16-bit mono reproducido directamente por [LiveAudioChannel],
// con caída automática a [AndroidSpeechSynthesisBackend] si no hay clave o red.
//
// CÓMO FUNCIONA:
// Consulta la clave OpenAI en [ApiProviderSettingsStore], envía `POST /v1/audio/speech`
// con `response_format: 'pcm'`, alimenta `AudioTrack` nativo en bloques y espera el drenaje
// calculado permitiendo interrupción inmediata (`stop()` / barge-in).
//
// POR QUÉ:
// Brinda voz neural natural real también cuando el usuario opera con OpenAI o fuera
// de Gemini Live (< 150 líneas, SRP).
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../../core/services/api_provider_models.dart';
import '../../../../core/services/api_provider_settings_store.dart';
import '../../../../core/services/voice/live_audio_channel.dart';
import 'voice_runtime.dart';

class OpenAiSpeechSynthesisBackend implements SpeechSynthesisBackend {
  OpenAiSpeechSynthesisBackend({
    required SpeechSynthesisBackend fallback,
    LiveAudioChannel? audio,
    this.rmsOut,
    this.voice = 'nova',
  }) : _fallback = fallback,
       _audio = audio ?? LiveAudioChannel();

  final SpeechSynthesisBackend _fallback;
  final LiveAudioChannel _audio;
  final ValueNotifier<double>? rmsOut;
  final String voice;

  http.Client? _activeClient;
  bool _cancelled = false;
  bool _speaking = false;

  @override
  Future<bool> speak(String text) => speakAndWait(text, onlineVoice: true);

  Future<bool> speakAndWait(String text, {bool onlineVoice = true}) async {
    final clean = text.trim();
    if (clean.isEmpty) return true;
    if (!onlineVoice) return _speakFallback(clean, onlineVoice: false);

    final apiKey = (await ApiProviderSettingsStore.shared.readApiKey(
      ApiProviderKind.openAi,
    ))?.trim();
    if (apiKey == null || apiKey.isEmpty) {
      return _speakFallback(clean, onlineVoice: onlineVoice);
    }

    _cancelled = false;
    _speaking = true;
    var openedAudio = false;
    final client = _activeClient = http.Client();
    final sw = Stopwatch()..start();
    try {
      final resp = await client
          .post(
            Uri.parse('https://api.openai.com/v1/audio/speech'),
            headers: {
              'Authorization': 'Bearer $apiKey',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'model': 'tts-1',
              'input': clean.length > 1500 ? clean.substring(0, 1500) : clean,
              'voice': voice,
              'response_format': 'pcm',
            }),
          )
          .timeout(const Duration(seconds: 25));
      if (_cancelled) return false;
      if (resp.statusCode >= 200 && resp.statusCode < 300 && resp.bodyBytes.isNotEmpty) {
        openedAudio = await _audio.startDuplex(captureMic: false);
        if (openedAudio) {
          final pcm = resp.bodyBytes;
          const chunkSize = 4800; // 100ms @ 24kHz 16-bit mono
          for (var offset = 0; offset < pcm.length && !_cancelled; offset += chunkSize) {
            final end = (offset + chunkSize).clamp(0, pcm.length);
            final slice = Uint8List.sublistView(pcm, offset, end);
            rmsOut?.value = LiveAudioChannel.normalizedPcmRms(slice);
            await _audio.writePcm(slice);
          }
          if (!_cancelled) {
            final totalMs = (pcm.length * 1000) ~/ 48000;
            final waitMs = (totalMs - sw.elapsedMilliseconds + 180).clamp(150, 35000);
            final deadline = DateTime.now().add(Duration(milliseconds: waitMs));
            while (!_cancelled && DateTime.now().isBefore(deadline)) {
              await Future<void>.delayed(const Duration(milliseconds: 80));
            }
            return !_cancelled;
          }
          return false;
        }
      }
    } catch (e) {
      debugPrint('[OpenAiTTS] fallback: $e');
    } finally {
      _speaking = false;
      rmsOut?.value = 0.0;
      if (identical(_activeClient, client)) _activeClient = null;
      client.close();
      if (openedAudio) await _audio.stopDuplex();
    }
    if (_cancelled) return false;
    return _speakFallback(clean, onlineVoice: onlineVoice);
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
    _activeClient?.close();
    _activeClient = null;
    await _audio.flushOutput();
    await _audio.stopDuplex();
    await _fallback.stop();
  }

  @override
  Future<bool> isSpeaking() async => _speaking || await _fallback.isSpeaking();
}
