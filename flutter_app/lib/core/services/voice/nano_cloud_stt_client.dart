import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../api_provider_service.dart';
import '../generative_inference_port.dart';
import 'nano_pcm_wav_encoder.dart';
import 'voice_system_bridge.dart';

part 'nano_cloud_stt_http.part.dart';

/// Cliente de transcripción profesional en la nube (Groq Whisper-v3, OpenAI y Gemini Audio).
///
/// QUÉ HACE:
/// Convierte bloques `PCM16 16kHz` en transcripciones de nivel estudio en español con
/// signos `¿? ¡!`, comas, puntos, tecnicismos y nombres propios sin recortar párrafos.
///
/// CÓMO FUNCIONA:
/// 1. Respeta estrictamente `CloudSynergyMode.localOnly` y verifica conectividad activa.
/// 2. Reutiliza las credenciales ya guardadas en [ApiProviderSettingsStore.shared]:
///    prioriza Groq (`whisper-large-v3-turbo`), luego OpenAI (`gpt-4o-mini-transcribe` / `whisper-1`)
///    y finalmente Gemini (`generateContent` multimodal sobre WAV en memoria).
///
/// POR QUÉ EXISTE:
/// Brinda dictado y transcripción profesional completa cuando hay red (< 120 líneas).
final class NanoCloudSttClient {
  NanoCloudSttClient._();
  static final NanoCloudSttClient instance = NanoCloudSttClient._();

  final ApiProviderSettingsStore _store = ApiProviderSettingsStore.shared;

  /// Comprueba si el modo nube está permitido y existe al menos una credencial STT válida.
  Future<bool> hasAvailableCloudStt() async {
    await CloudGenerativeInferenceAdapter.ensureLoaded();
    if (CloudGenerativeInferenceAdapter.currentMode == CloudSynergyMode.localOnly) {
      return false;
    }
    final net = await VoiceSystemBridge.getNetworkTransport();
    if (net == 'none') return false;
    for (final kind in const [
      ApiProviderKind.groq,
      ApiProviderKind.openAi,
      ApiProviderKind.gemini,
    ]) {
      final key = await _store.readApiKey(kind);
      if (key != null && key.trim().isNotEmpty) return true;
    }
    return false;
  }

  /// Transcribe `pcm16k` completo dividiéndolo en segmentos naturales si supera 24 segundos.
  Future<String?> transcribePcm16(
    Uint8List pcm16k, {
    String language = 'es',
    List<String> vocabularyHints = const [],
  }) async {
    if (pcm16k.length < 1600 || !await hasAvailableCloudStt()) return null;
    final lang = language.split(RegExp(r'[-_]')).first.toLowerCase();
    final effectiveLang = lang.isEmpty ? 'es' : lang;
    final chunks = NanoPcmWavEncoder.splitPcm16AtSilence(pcm16k, maxSeconds: 24);
    final parts = <String>[];

    for (final chunk in chunks) {
      final wav = NanoPcmWavEncoder.encodePcm16kMonoWav(chunk);
      final text = await _transcribeSingleWav(
        wav,
        language: effectiveLang,
        hints: vocabularyHints,
      );
      if (text == null) return parts.isEmpty ? null : parts.join(' ').trim();
      if (text.isNotEmpty) parts.add(text);
    }
    final joined = parts.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return joined.isEmpty ? null : joined;
  }

  Future<String?> _transcribeSingleWav(
    Uint8List wavBytes, {
    required String language,
    required List<String> hints,
  }) async {
    try {
      return await _transcribeSingleWavChain(
        wavBytes,
        language: language,
        hints: hints,
      );
    } on _CloudSttNetworkError {
      // V24: fallo real de red → el llamador cae a whisper local sin esperar la cadena.
      return null;
    }
  }

  Future<String?> _transcribeSingleWavChain(
    Uint8List wavBytes, {
    required String language,
    required List<String> hints,
  }) async {
    final groqKey = await _store.readApiKey(ApiProviderKind.groq);
    if (groqKey != null && groqKey.isNotEmpty) {
      final groqCfg = await _store.loadForProvider(ApiProviderKind.groq);
      // H1: Groq exige la ruta `/openai/v1`; si el usuario guardó solo el host, añadirla.
      var groqBase = groqCfg.baseUrl.trim();
      if (!groqBase.contains('/openai/v1')) {
        groqBase = '${groqBase.replaceAll(RegExp(r'/+$'), '')}/openai/v1';
      }
      final res = await _postOpenAiWhisperMultipart(
        baseUrl: groqBase,
        apiKey: groqKey,
        model: 'whisper-large-v3-turbo',
        wavBytes: wavBytes,
        language: language,
        hints: hints,
      );
      if (res != null) return res;
    }

    final openAiKey = await _store.readApiKey(ApiProviderKind.openAi);
    if (openAiKey != null && openAiKey.isNotEmpty) {
      final openAiCfg = await _store.loadForProvider(ApiProviderKind.openAi);
      for (final model in const ['gpt-4o-mini-transcribe', 'whisper-1']) {
        final res = await _postOpenAiWhisperMultipart(
          baseUrl: openAiCfg.baseUrl,
          apiKey: openAiKey,
          model: model,
          wavBytes: wavBytes,
          language: language,
          hints: hints,
        );
        if (res != null) return res;
      }
    }

    final geminiKey = await _store.readApiKey(ApiProviderKind.gemini);
    if (geminiKey != null && geminiKey.isNotEmpty) {
      final geminiCfg = await _store.loadForProvider(ApiProviderKind.gemini);
      return _postGeminiAudioWav(
        baseUrl: geminiCfg.baseUrl,
        apiKey: geminiKey,
        configuredModel: geminiCfg.model,
        wavBytes: wavBytes,
        hints: hints,
      );
    }
    return null;
  }
}
