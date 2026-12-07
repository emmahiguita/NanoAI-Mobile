// supertonic_tts_model_store.dart — Almacén del modelo TTS Supertonic 3 (int8).
//
// QUÉ HACE: descarga y extrae `sherpa-onnx-supertonic-3-tts-int8-2026-05-11` (129 MB,
// 10 voces en español, 24 kHz, 31 idiomas) en `<support>/tts_models/supertonic-3-int8/`.
// CÓMO FUNCIONA: single-flight, descarga a `.part`, extrae en `Isolate.run` con
// [extractTarBz2ToDirSync] plano y valida los 7 artefactos. Lee automáticamente de
// disco si ya está descargado (sin re-descargar). POR QUÉ: voz local mucho más natural
// que VITS CSS10 para dispositivos con RAM suficiente (< 199 líneas).
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'sherpa_tts_model_spec.dart';
import 'tts_tar_util.dart';

class SupertonicTtsModelStore {
  SupertonicTtsModelStore._();
  static final SupertonicTtsModelStore instance = SupertonicTtsModelStore._();

  static const String archiveUrl =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/'
      'sherpa-onnx-supertonic-3-tts-int8-2026-05-11.tar.bz2';
  static const String _folderName = 'supertonic-3-int8';

  /// (archivo, tamaño mínimo en bytes para considerarlo válido).
  static const List<(String, int)> _files = [
    ('duration_predictor.int8.onnx', 500 * 1024),
    ('text_encoder.int8.onnx', 1024 * 1024),
    ('vector_estimator.int8.onnx', 500 * 1024),
    ('vocoder.int8.onnx', 500 * 1024),
    ('tts.json', 100),
    ('unicode_indexer.bin', 10 * 1024),
    ('voice.bin', 10 * 1024),
  ];

  final ValueNotifier<double> downloadProgress = ValueNotifier<double>(0.0);

  String? _dirPath;
  Future<bool>? _inFlight;

  Future<Directory> _modelDir() async {
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}/tts_models/$_folderName');
  }

  /// Comprueba si los 7 artefactos ya existen y son válidos en disco.
  Future<bool> checkReady() async {
    try {
      final dir = await _modelDir();
      for (final (name, minBytes) in _files) {
        final f = File('${dir.path}${Platform.pathSeparator}$name');
        if (!await f.exists() || await f.length() < minBytes) return false;
      }
      _dirPath = dir.path;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Descarga y extrae en segundo plano (single-flight); `false` sin red.
  Future<bool> ensureDownloaded() {
    final running = _inFlight;
    if (running != null) return running;
    final future = _downloadAndExtract();
    _inFlight = future;
    return future.whenComplete(() {
      if (identical(_inFlight, future)) _inFlight = null;
    });
  }

  /// Construye el spec para el worker si el modelo está listo.
  Future<SherpaTtsModelSpec?> spec({int sid = 0, String lang = 'es'}) async {
    if (!await checkReady()) return null;
    final dir = _dirPath!;
    final sep = Platform.pathSeparator;
    return SherpaTtsModelSpec(
      kind: SherpaTtsModelKind.supertonic,
      durationPredictor: '$dir${sep}duration_predictor.int8.onnx',
      textEncoder: '$dir${sep}text_encoder.int8.onnx',
      vectorEstimator: '$dir${sep}vector_estimator.int8.onnx',
      vocoder: '$dir${sep}vocoder.int8.onnx',
      ttsJson: '$dir${sep}tts.json',
      unicodeIndexer: '$dir${sep}unicode_indexer.bin',
      voiceStyle: '$dir${sep}voice.bin',
      sid: sid,
      lang: lang,
    );
  }

  Future<bool> _downloadAndExtract() async {
    final client = http.Client();
    File? tmpArchive;
    try {
      final dir = await _modelDir();
      if (!await dir.exists()) await dir.create(recursive: true);
      tmpArchive = File('${dir.path}${Platform.pathSeparator}download.tar.bz2.part');
      final res = await client
          .send(http.Request('GET', Uri.parse(archiveUrl)))
          .timeout(const Duration(seconds: 30));
      if (res.statusCode < 200 || res.statusCode >= 300) return false;
      final total = res.contentLength ?? 0;
      var received = 0;
      final sink = tmpArchive.openWrite();
      try {
        await for (final chunk in res.stream.timeout(const Duration(seconds: 60))) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) {
            downloadProgress.value = (received / total).clamp(0.0, 1.0);
          }
        }
      } finally {
        await sink.close();
      }

      final archivePath = tmpArchive.path;
      final dirPath = dir.path;
      final extracted = await Isolate.run(
        () => extractTarBz2ToDirSync(archivePath, dirPath, flat: true, minFiles: 7),
      );
      return extracted && await checkReady();
    } catch (e) {
      debugPrint('[supertonic_tts] download/extract error: $e');
      return false;
    } finally {
      client.close();
      if (tmpArchive != null) {
        try { if (await tmpArchive.exists()) await tmpArchive.delete(); } catch (_) {}
      }
    }
  }
}
