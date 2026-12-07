// piper_tts_model_store.dart — Almacén de la voz Piper española (es_MX-claude-high).
//
// QUÉ HACE: descarga y extrae `vits-piper-es_MX-claude-high` (67 MB, 1 voz, 22050 Hz)
// en `<support>/tts_models/vits-piper-es_MX-claude-high/` conservando `espeak-ng-data`
// (el motor fonemiza con espeak). Lee automáticamente de disco si ya está descargado.
// CÓMO FUNCIONA: single-flight, descarga a `.part`, extracción en `Isolate.run` con
// [extractTarBz2ToDirSync] preservando estructura. POR QUÉ: voz local natural y ligera
// para gamas medias/bajas, mejor que VITS CSS10 (< 199 líneas).
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'sherpa_tts_model_spec.dart';
import 'tts_tar_util.dart';

class PiperTtsModelStore {
  PiperTtsModelStore._();
  static final PiperTtsModelStore instance = PiperTtsModelStore._();

  static const String archiveUrl =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/'
      'vits-piper-es_MX-claude-high.tar.bz2';
  static const String _folderName = 'vits-piper-es_MX-claude-high';
  static const String _modelName = 'es_MX-claude-high.onnx';

  final ValueNotifier<double> downloadProgress = ValueNotifier<double>(0.0);

  String? _dirPath;
  Future<bool>? _inFlight;

  Future<Directory> _modelDir() async {
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}/tts_models/$_folderName');
  }

  /// Comprueba que el ONNX, tokens y espeak-ng-data ya estén en disco y sean válidos.
  Future<bool> checkReady() async {
    try {
      final dir = await _modelDir();
      final sep = Platform.pathSeparator;
      final model = File('${dir.path}$sep$_modelName');
      final tokens = File('${dir.path}${sep}tokens.txt');
      final phondata = File('${dir.path}${sep}espeak-ng-data${sep}phondata');
      final esDict = File('${dir.path}${sep}espeak-ng-data${sep}es_dict');
      if (await model.exists() &&
          await model.length() > 10 * 1024 * 1024 &&
          await tokens.exists() &&
          await tokens.length() > 500 &&
          await phondata.exists() &&
          await esDict.exists()) {
        _dirPath = dir.path;
        return true;
      }
      return false;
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

  /// Construye el spec para el worker si la voz está lista.
  Future<SherpaTtsModelSpec?> spec() async {
    if (!await checkReady()) return null;
    final dir = _dirPath!;
    final sep = Platform.pathSeparator;
    return SherpaTtsModelSpec(
      kind: SherpaTtsModelKind.piper,
      modelPath: '$dir$sep$_modelName',
      tokensPath: '$dir${sep}tokens.txt',
      dataDir: '$dir${sep}espeak-ng-data',
      sid: 0,
      lang: 'es',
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
      // Extrae TODO el árbol (espeak-ng-data incluye cientos de archivos de fonemas).
      final extracted = await Isolate.run(
        () => extractTarBz2ToDirSync(archivePath, dirPath, minFiles: 10),
      );
      return extracted && await checkReady();
    } catch (e) {
      debugPrint('[piper_tts] download/extract error: $e');
      return false;
    } finally {
      client.close();
      if (tmpArchive != null) {
        try { if (await tmpArchive.exists()) await tmpArchive.delete(); } catch (_) {}
      }
    }
  }
}
