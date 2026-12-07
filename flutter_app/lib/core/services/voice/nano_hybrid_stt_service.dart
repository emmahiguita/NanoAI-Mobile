import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:nanoai/features/automation/engine/voice/orchestration/voice_transcript_rescorer.dart';
import '../nano_runtime_api.dart';
import 'nano_cloud_stt_client.dart';
import 'nano_pcm_wav_encoder.dart';
import 'nano_sherpa_whisper_stt.dart';
import 'nano_whisper_model_store.dart';
import 'voice_system_bridge.dart';

/// Orquestador híbrido de voz a texto profesional (Cloud ASR + Sherpa Whisper Base + Rescate).
///
/// QUÉ HACE:
/// Unifica el dictado del compositor, los turnos de voz conversacional y la transcripción de
/// archivos multimedia bajo una **única captura de micrófono** sin cortes ni pérdida de audio.
///
/// CÓMO FUNCIONA:
/// 1. Si hay motor Cloud (Groq/OpenAI/Gemini) o Whisper local listo, captura una sola vez el
///    PCM 16kHz con pre-roll de 600ms y adapta el silencio a frases cortas o párrafos extensos.
/// 2. Transcribe ese mismo buffer con Cloud ASR (precisión y puntuación de estudio) y cae en
///    memoria a [NanoSherpaWhisperStt] sin volver a abrir jamás un segundo micrófono.
/// 3. Si aún descarga Whisper en frío y sin clave cloud, usa `startVoiceRecognition` rescatando
///    cualquier PCM rechazado por pipes OEM (`consumeUntranscribedPcm`).
///
/// POR QUÉ EXISTE:
/// Elimina el bug del "triple micrófono", los cortes de 3–15s y los textos truncados (< 165 líneas).
final class NanoHybridSttService {
  NanoHybridSttService._();
  static final NanoHybridSttService instance = NanoHybridSttService._();

  /// Captura una intervención completa (corta o párrafo) y devuelve la transcripción refinada.
  Future<String?> captureAndTranscribe({
    String language = 'es-ES',
    List<String> biasingHints = const [],
    Iterable<String> knownContacts = const [],
    bool manualDictation = false,
    ValueChanged<String>? onStatus,
  }) async {
    final cloudReady = await NanoCloudSttClient.instance.hasAvailableCloudStt();
    final whisperReady = await NanoWhisperModelStore.instance.checkReady();

    if (cloudReady || whisperReady) {
      if (!whisperReady) {
        unawaited(NanoWhisperModelStore.instance.ensureDownloaded());
      }
      onStatus?.call(
        manualDictation
            ? 'Escuchando… toca Detener cuando termines'
            : 'Escuchando… habla con naturalidad',
      );
      final pcm = await VoiceSystemBridge.captureUtterancePcm(
        manualDictation: manualDictation,
      );
      if (pcm == null || pcm.length < 1600) return null;

      onStatus?.call('Transcribiendo con precisión…');
      final raw = await transcribePcmBuffer(
        pcm,
        language: language,
        biasingHints: biasingHints,
      );
      if (raw == null || raw.trim().isEmpty) return null;
      return VoiceTranscriptRescorer.refineTranscript(raw, knownContacts);
    }

    // Arranque inicial sin claves cloud y mientras termina de bajar Whisper base.
    unawaited(NanoWhisperModelStore.instance.ensureDownloaded());
    onStatus?.call('Escuchando…');
    final nativeRaw = await NanoRuntimeApi.instance.startVoiceRecognition(
      language: language,
      biasingStrings: biasingHints,
    );
    if (nativeRaw != null && nativeRaw.trim().isNotEmpty) {
      return VoiceTranscriptRescorer.refineTranscript(nativeRaw, knownContacts);
    }

    // Si el pipe OEM falló tras hablar, rescatamos el PCM ya capturado sin re-grabar.
    final rescuedPcm = await VoiceSystemBridge.consumeUntranscribedPcm();
    if (rescuedPcm != null && rescuedPcm.length >= 1600) {
      onStatus?.call('Procesando audio capturado…');
      final rescuedText = await transcribePcmBuffer(
        rescuedPcm,
        language: language,
        biasingHints: biasingHints,
      );
      if (rescuedText != null && rescuedText.trim().isNotEmpty) {
        return VoiceTranscriptRescorer.refineTranscript(rescuedText, knownContacts);
      }
    }
    return null;
  }

  /// Transcribe un buffer `PCM16 16kHz` en memoria probando Cloud ASR y cayendo a Whisper FFI.
  Future<String?> transcribePcmBuffer(
    Uint8List pcm16k, {
    String language = 'es-ES',
    List<String> biasingHints = const [],
  }) async {
    final cloudText = await NanoCloudSttClient.instance.transcribePcm16(
      pcm16k,
      language: language,
      vocabularyHints: biasingHints,
    );
    if (cloudText != null && cloudText.trim().isNotEmpty) {
      return cloudText.trim();
    }
    final offlineText = await NanoSherpaWhisperStt.instance.transcribePcm16(
      pcm16k,
      language: language,
    );
    return offlineText?.trim().isNotEmpty == true ? offlineText!.trim() : null;
  }

  /// Decodifica y transcribe un archivo de audio (`.m4a`, `.opus`, `.mp3`, `.ogg`, `.wav`).
  Future<String?> transcribeFile(
    File audioFile, {
    String language = 'es-ES',
    List<String> biasingHints = const [],
  }) async {
    if (!await audioFile.exists() || await audioFile.length() == 0) return null;
    File? tempWav;
    try {
      var target = audioFile;
      if (!audioFile.path.toLowerCase().endsWith('.wav')) {
        final wavPath = await NanoRuntimeApi.instance.convertAudioToWav(audioFile.path);
        if (wavPath == null) return null;
        target = File(wavPath);
        tempWav = target;
      }
      final wavBytes = await target.readAsBytes();
      final pcm16k = NanoPcmWavEncoder.decodeWavToPcm16kMono(wavBytes);
      if (pcm16k == null || pcm16k.length < 1600) return null;
      return await transcribePcmBuffer(
        pcm16k,
        language: language,
        biasingHints: biasingHints,
      );
    } catch (e) {
      debugPrint('[hybrid_stt] file transcribe error: $e');
      return null;
    } finally {
      if (tempWav != null) {
        try { if (await tempWav.exists()) await tempWav.delete(); } catch (_) {}
      }
    }
  }
}
