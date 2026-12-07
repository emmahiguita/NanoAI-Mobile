// sherpa_tts_model_store.dart — Descarga y almacenamiento local del modelo TTS neural en español.
// QUÉ HACE: Verifica, descarga con progreso real y extrae en background (`Isolate.run`)
//           `vits-coqui-es-css10` (64 MB) para síntesis offline con `sherpa_onnx`.
// CÓMO FUNCIONA: Mantiene estado reactivo en [state], descarga single-flight por streaming
//                HTTP y descomprime `.tar.bz2` fuera del isolate principal.
// POR QUÉ EXISTE: Permite voz natural 100% offline sin congelar la UI (< 185 líneas).
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

enum SherpaTtsDownloadStatus { idle, downloading, extracting, ready, error }

class SherpaTtsStoreState {
  const SherpaTtsStoreState({
    required this.status,
    this.progress = 0.0,
  });

  final SherpaTtsDownloadStatus status;
  final double progress;
}

/// Gestor del modelo VITS español (`vits-coqui-es-css10`) para `sherpa_onnx`.
class SherpaTtsModelStore {
  SherpaTtsModelStore._();

  static final SherpaTtsModelStore instance = SherpaTtsModelStore._();

  static const String modelArchiveUrl =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-coqui-es-css10.tar.bz2';
  static const String _folderName = 'vits-coqui-es-css10';

  final ValueNotifier<SherpaTtsStoreState> state = ValueNotifier(
    const SherpaTtsStoreState(status: SherpaTtsDownloadStatus.idle),
  );

  String? _modelPath;
  String? _tokensPath;
  Future<bool>? _inFlight;

  String? get modelPath => _modelPath;
  String? get tokensPath => _tokensPath;
  bool get isReady => _modelPath != null && _tokensPath != null;

  /// Verifica en disco si `model.onnx` y `tokens.txt` ya están listos.
  Future<bool> checkReady() async {
    if (isReady) {
      _setState(SherpaTtsDownloadStatus.ready, 1.0);
      return true;
    }
    try {
      final dir = await _modelDir();
      final model = File('${dir.path}/model.onnx');
      final tokens = File('${dir.path}/tokens.txt');
      if (await model.exists() &&
          await tokens.exists() &&
          await model.length() > 1024 * 1024 &&
          await tokens.length() > 10) {
        _modelPath = model.path;
        _tokensPath = tokens.path;
        _setState(SherpaTtsDownloadStatus.ready, 1.0);
        return true;
      }
    } catch (_) {}
    return false;
  }

  /// Descarga y extrae el modelo español en segundo plano (single-flight).
  Future<bool> ensureDownloaded() async {
    if (await checkReady()) return true;
    final running = _inFlight;
    if (running != null) return running;
    final future = _downloadAndExtract();
    _inFlight = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlight, future)) _inFlight = null;
    }
  }

  void _setState(SherpaTtsDownloadStatus status, [double progress = 0.0]) {
    state.value = SherpaTtsStoreState(status: status, progress: progress);
  }

  Future<Directory> _modelDir() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/tts_models/$_folderName');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<bool> _downloadAndExtract() async {
    final client = http.Client();
    File? tmpArchive;
    try {
      _setState(SherpaTtsDownloadStatus.downloading, 0.0);
      final dir = await _modelDir();
      tmpArchive = File('${dir.path}/download.tar.bz2.part');
      final req = http.Request('GET', Uri.parse(modelArchiveUrl));
      final res = await client.send(req).timeout(const Duration(seconds: 30));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        _setState(SherpaTtsDownloadStatus.error);
        return false;
      }

      final total = res.contentLength ?? 0;
      var received = 0;
      final sink = tmpArchive.openWrite();
      try {
        await for (final chunk in res.stream) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) {
            _setState(
              SherpaTtsDownloadStatus.downloading,
              (received / total).clamp(0.0, 1.0),
            );
          }
        }
      } finally {
        await sink.close();
      }

      _setState(SherpaTtsDownloadStatus.extracting, 1.0);
      final archivePath = tmpArchive.path;
      final dirPath = dir.path;
      final extracted = await Isolate.run(
        () => _extractTarBz2ToDir(archivePath, dirPath),
      );
      if (extracted) {
        _modelPath = '$dirPath/model.onnx';
        _tokensPath = '$dirPath/tokens.txt';
        _setState(SherpaTtsDownloadStatus.ready, 1.0);
        return true;
      }
      _setState(SherpaTtsDownloadStatus.error);
      return false;
    } catch (e) {
      debugPrint('[sherpa_tts] download/extract error: $e');
      _setState(SherpaTtsDownloadStatus.error);
      return false;
    } finally {
      client.close();
      if (tmpArchive != null) {
        try {
          if (await tmpArchive.exists()) await tmpArchive.delete();
        } catch (_) {}
      }
    }
  }
}

bool _extractTarBz2ToDir(String archivePath, String dirPath) {
  final bz2Bytes = File(archivePath).readAsBytesSync();
  final tarBytes = BZip2Decoder().decodeBytes(bz2Bytes);
  final archive = TarDecoder().decodeBytes(tarBytes);

  var wroteModel = false;
  var wroteTokens = false;
  for (final entry in archive) {
    if (!entry.isFile) continue;
    final lower = entry.name.toLowerCase();
    if (lower.endsWith('.onnx')) {
      File('$dirPath/model.onnx').writeAsBytesSync(
        entry.content as List<int>,
        flush: true,
      );
      wroteModel = true;
    } else if (lower.endsWith('tokens.txt')) {
      File('$dirPath/tokens.txt').writeAsBytesSync(
        entry.content as List<int>,
        flush: true,
      );
      wroteTokens = true;
    }
  }
  return wroteModel && wroteTokens;
}
