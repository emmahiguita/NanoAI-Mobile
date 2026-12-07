// desktop_pcm_tts_player.dart — Reproducción de PCM neural en escritorio Windows.
//
// QUÉ HACE: Convierte PCM16 mono a WAV temporal y lo reproduce por el reproductor
//           nativo MCI (`playAudioFile`), esperando el drenaje y soportando cancelación.
// CÓMO FUNCIONA: El canal `com.nanoai/live_audio` solo existe en Android; en Windows
//                Sherpa/OpenAI/OmniVoice no tenían salida y caían a SAPI robótica.
// POR QUÉ: Corrige la causa raíz de "voz no natural" en escritorio (auditoría V02).
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../nano_runtime_api.dart';
import 'nano_pcm_wav_encoder.dart';

/// Reproductor de locuciones PCM en Windows; en otras plataformas devuelve `false`.
class DesktopPcmTtsPlayer {
  DesktopPcmTtsPlayer._();

  static final DesktopPcmTtsPlayer instance = DesktopPcmTtsPlayer._();

  /// WAV temporal de sobrescritura; una locución activa por vez (backends son secuenciales).
  static final String _outPath =
      '${Directory.systemTemp.path}${Platform.pathSeparator}nano_tts_desktop.wav';

  /// Solo Windows tiene el reproductor MCI nativo de escritorio.
  static bool get supported => !kIsWeb && Platform.isWindows;

  /// Reproduce [pcm] (PCM16 mono a [sampleRate] Hz) hasta el drenaje o la cancelación.
  /// Devuelve `true` si la locución terminó completa, `false` si fue cancelada o falló.
  Future<bool> play(
    Uint8List pcm, {
    int sampleRate = 24000,
    bool Function()? isCancelled,
  }) async {
    if (!supported || pcm.isEmpty) return false;
    final wav = NanoPcmWavEncoder.encodeWav(pcm, sampleRate: sampleRate);
    final file = File(_outPath);
    try {
      await file.writeAsBytes(wav, flush: true);
    } catch (_) {
      return false;
    }
    final started = await NanoRuntimeApi.instance.playAudioFile(file.path);
    if (!started) return false;
    final totalMs = (pcm.length * 1000) ~/ (sampleRate * 2);
    final deadline = DateTime.now().add(Duration(milliseconds: totalMs + 120));
    while (DateTime.now().isBefore(deadline)) {
      if (isCancelled?.call() ?? false) {
        await NanoRuntimeApi.instance.stopAudioFile();
        return false;
      }
      await Future<void>.delayed(const Duration(milliseconds: 80));
    }
    return true;
  }

  /// Detiene la locución en curso (barge-in de escritorio).
  Future<void> stop() async {
    if (!supported) return;
    try {
      await NanoRuntimeApi.instance.stopAudioFile();
    } catch (_) {
      // El reproductor puede no estar abierto; sin efecto secundario.
    }
  }
}
