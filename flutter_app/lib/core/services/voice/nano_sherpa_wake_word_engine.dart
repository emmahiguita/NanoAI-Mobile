import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

/// Motor offline de Wake Word ("Oye Nano") basado en `sherpa_onnx` (`KeywordSpotter`).
///
/// QUÉ HACE: detecta palabras clave de activación sobre PCM 16kHz mono 16-bit de forma
/// 100% local sin enviar audio a la nube hasta detectar el wake word.
/// CÓMO FUNCIONA: busca un modelo transducer KWS instalado en `<appDocs>/models/kws/`
/// (`encoder*.onnx`, `decoder*.onnx`, `joiner*.onnx`, `tokens.txt` y `keywords.txt`),
/// inicializa `sherpa.initBindings()` y decodifica frames incrementalmente.
/// POR QUÉ EXISTE: habilita wake word de bajo consumo sin simular detecciones cuando
/// el paquete ONNX aún no se ha descargado en el dispositivo.
class NanoSherpaWakeWordEngine {
  sherpa.KeywordSpotter? _spotter;
  sherpa.OnlineStream? _stream;
  bool _initialized = false;
  bool _disposed = false;
  String? _statusReason;

  bool get isReady => _initialized && _spotter != null && _stream != null && !_disposed;
  String get statusReason => _statusReason ?? (isReady ? 'ready' : 'not_initialized');

  /// Inicializa el motor KWS si los archivos ONNX existen en `<appDocs>/models/kws/`.
  Future<bool> initialize({String? customModelDir}) async {
    if (_disposed) return false;
    if (isReady) return true;
    try {
      final dir = await _resolveModelDir(customModelDir);
      if (dir == null || !await dir.exists()) {
        _statusReason = 'missing_kws_dir';
        return false;
      }
      final files = dir.listSync().whereType<File>().toList(growable: false);
      String? find(bool Function(String name) test) {
        for (final f in files) {
          final name = f.uri.pathSegments.last.toLowerCase();
          if (test(name)) return f.path;
        }
        return null;
      }

      final encoder = find((n) => n.contains('encoder') && n.endsWith('.onnx'));
      final decoder = find((n) => n.contains('decoder') && n.endsWith('.onnx'));
      final joiner = find((n) => n.contains('joiner') && n.endsWith('.onnx'));
      final tokens = find((n) => n == 'tokens.txt');
      final keywords = find((n) => n == 'keywords.txt');

      if (encoder == null || decoder == null || joiner == null || tokens == null) {
        _statusReason = 'incomplete_kws_model';
        return false;
      }

      sherpa.initBindings();
      final config = sherpa.KeywordSpotterConfig(
        feat: const sherpa.FeatureConfig(sampleRate: 16000, featureDim: 80),
        model: sherpa.OnlineModelConfig(
          transducer: sherpa.OnlineTransducerModelConfig(
            encoder: encoder,
            decoder: decoder,
            joiner: joiner,
          ),
          tokens: tokens,
          numThreads: 1,
          provider: 'cpu',
        ),
        keywordsFile: keywords ?? '',
        keywordsScore: 1.5,
        keywordsThreshold: 0.25,
      );
      final spotter = sherpa.KeywordSpotter(config);
      final stream = spotter.createStream();
      _spotter = spotter;
      _stream = stream;
      _initialized = true;
      _statusReason = 'ready';
      debugPrint('[kws_sherpa] KeywordSpotter listo desde ${dir.path}');
      return true;
    } catch (e) {
      _statusReason = 'init_error: $e';
      debugPrint('[kws_sherpa] no inicializado: $e');
      disposeResourcesOnly();
      return false;
    }
  }

  /// Alimenta un chunk PCM16 little-endian (16kHz mono) y devuelve el wake word si se detectó.
  String? processPcm16(Uint8List pcm16k) {
    final spotter = _spotter;
    final stream = _stream;
    if (!isReady || spotter == null || stream == null || pcm16k.length < 2) {
      return null;
    }
    final samples = _pcm16ToFloat32(pcm16k);
    stream.acceptWaveform(samples: samples, sampleRate: 16000);
    while (spotter.isReady(stream)) {
      spotter.decode(stream);
    }
    final detected = spotter.getResult(stream).keyword.trim();
    if (detected.isNotEmpty) {
      spotter.reset(stream);
      return detected;
    }
    return null;
  }

  void disposeResourcesOnly() {
    final stream = _stream;
    final spotter = _spotter;
    _stream = null;
    _spotter = null;
    _initialized = false;
    try {
      stream?.free();
    } catch (_) {}
    try {
      spotter?.free();
    } catch (_) {}
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    disposeResourcesOnly();
  }

  Future<Directory?> _resolveModelDir(String? customDir) async {
    if (customDir != null && customDir.trim().isNotEmpty) {
      return Directory(customDir.trim());
    }
    final docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}${Platform.pathSeparator}models${Platform.pathSeparator}kws');
  }

  Float32List _pcm16ToFloat32(Uint8List pcm) {
    final count = pcm.length ~/ 2;
    final out = Float32List(count);
    for (var i = 0; i < count; i++) {
      var s = (pcm[i * 2 + 1] << 8) | (pcm[i * 2] & 0xFF);
      if (s >= 0x8000) s -= 0x10000;
      out[i] = s / 32768.0;
    }
    return out;
  }
}
