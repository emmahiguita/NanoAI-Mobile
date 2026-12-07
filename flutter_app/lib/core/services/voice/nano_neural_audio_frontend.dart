import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'nano_audio_frontend_store.dart';

/// Resultado del front-end neuronal sobre un frame PCM 16kHz.
class NeuralAudioFrame {
  const NeuralAudioFrame({required this.pcm16k, required this.hasSpeech});
  final Uint8List pcm16k;
  final bool hasSpeech;
}

/// Front-end acústico neuronal en tiempo real: `Silero VAD` (MIT) + `GTCRN` opcional.
///
/// QUÉ HACE:
/// Detecta con red neuronal si existe voz humana activa en cada bloque de 32 ms para
/// evitar falsos *barge-in* mientras Nano habla, preservando intactas las consonantes
/// ya limpiadas por el hardware Android (`VOICE_COMMUNICATION` + AEC + NS + AGC).
///
/// CÓMO FUNCIONA:
/// Mantiene `enableDenoiser = false` por defecto para no aplicar doble supresión sobre
/// el DSP del teléfono ni cargar el Isolate principal con 50 pasadas GTCRN/s.
///
/// POR QUÉ EXISTE:
/// Mejora la detección de voz real sin deformar fonemas suaves (< 180 líneas).
class NanoNeuralAudioFrontend {
  NanoNeuralAudioFrontend({this.enableDenoiser = false});

  /// Bandera A/B: permite desactivar GTCRN y dejar solo Silero VAD para pruebas en el OPPO.
  bool enableDenoiser;

  static const int _sampleRate = 16000;
  static const int _vadWindow = 512; // 32 ms @ 16 kHz
  static const Duration _hangover = Duration(milliseconds: 650);

  sherpa.OnlineSpeechDenoiser? _denoiser;
  sherpa.VoiceActivityDetector? _vad;
  final List<double> _vadCarry = <double>[];
  DateTime _lastSpeechAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _initialized = false;
  bool _disposed = false;

  bool get hasDenoiser => _denoiser != null;
  bool get hasVad => _vad != null;

  /// Carga `GTCRN` y `Silero VAD` si están en disco, o inicia su descarga en segundo plano.
  Future<void> initialize() async {
    if (_disposed || _initialized) return;
    final store = NanoAudioFrontendStore.instance;
    final ready = await store.checkReady();
    if (!ready) {
      unawaited(store.ensureDownloaded());
      return;
    }
    try {
      sherpa.initBindings();
      final gtcrnPath = store.gtcrnPath;
      if (gtcrnPath != null && _denoiser == null) {
        _denoiser = sherpa.OnlineSpeechDenoiser(
          sherpa.OnlineSpeechDenoiserConfig(
            model: sherpa.OfflineSpeechDenoiserModelConfig(
              gtcrn: sherpa.OfflineSpeechDenoiserGtcrnModelConfig(model: gtcrnPath),
              numThreads: 1,
              debug: false,
              provider: 'cpu',
            ),
          ),
        );
      }
      final sileroPath = store.sileroPath;
      if (sileroPath != null && _vad == null) {
        _vad = sherpa.VoiceActivityDetector(
          config: sherpa.VadModelConfig(
            sileroVad: sherpa.SileroVadModelConfig(
              model: sileroPath,
              threshold: 0.42,
              minSilenceDuration: 0.55,
              minSpeechDuration: 0.12,
              windowSize: _vadWindow,
            ),
            sampleRate: _sampleRate,
            numThreads: 1,
            debug: false,
          ),
          bufferSizeInSeconds: 10,
        );
      }
      _initialized = true;
      debugPrint('[audio_frontend] listo denoiser=${_denoiser != null} vad=${_vad != null}');
    } catch (e) {
      debugPrint('[audio_frontend] fallback passthrough: $e');
      _freeNative();
    }
  }

  /// Procesa un chunk PCM16 16kHz mono devolviendo audio limpio y estado de voz Silero.
  NeuralAudioFrame processPcm16(Uint8List pcm16k) {
    if (_disposed || pcm16k.length < 2 || (!_initialized && _denoiser == null && _vad == null)) {
      return NeuralAudioFrame(pcm16k: pcm16k, hasSpeech: true);
    }
    var samples = _pcm16ToFloat32(pcm16k);
    var outPcm = pcm16k;

    final denoiser = enableDenoiser ? _denoiser : null;
    if (denoiser != null) {
      final denoised = denoiser.run(samples: samples, sampleRate: _sampleRate);
      if (denoised.samples.isNotEmpty) {
        samples = denoised.samples;
        outPcm = _float32ToPcm16(samples);
      }
    }

    var speech = true;
    final vad = _vad;
    if (vad != null) {
      for (var i = 0; i < samples.length; i++) {
        _vadCarry.add(samples[i]);
      }
      while (_vadCarry.length >= _vadWindow) {
        final win = Float32List(_vadWindow);
        for (var i = 0; i < _vadWindow; i++) {
          win[i] = _vadCarry[i];
        }
        _vadCarry.removeRange(0, _vadWindow);
        vad.acceptWaveform(win);
        if (vad.isDetected()) _lastSpeechAt = DateTime.now();
        while (!vad.isEmpty()) {
          vad.pop();
        }
      }
      speech = DateTime.now().difference(_lastSpeechAt) <= _hangover;
    }
    return NeuralAudioFrame(pcm16k: outPcm, hasSpeech: speech);
  }

  void _freeNative() {
    final d = _denoiser;
    final v = _vad;
    _denoiser = null;
    _vad = null;
    _initialized = false;
    _vadCarry.clear();
    try { d?.free(); } catch (_) {}
    try { v?.free(); } catch (_) {}
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _freeNative();
  }

  static Float32List _pcm16ToFloat32(Uint8List pcm) {
    final n = pcm.length ~/ 2;
    final out = Float32List(n);
    for (var i = 0; i < n; i++) {
      var s = (pcm[i * 2 + 1] << 8) | (pcm[i * 2] & 0xFF);
      if (s >= 0x8000) s -= 0x10000;
      out[i] = s / 32768.0;
    }
    return out;
  }

  static Uint8List _float32ToPcm16(Float32List samples) {
    final out = Uint8List(samples.length * 2);
    for (var i = 0; i < samples.length; i++) {
      final s = (samples[i].clamp(-1.0, 1.0) * 32767.0).round();
      out[i * 2] = s & 0xFF;
      out[i * 2 + 1] = (s >> 8) & 0xFF;
    }
    return out;
  }
}
