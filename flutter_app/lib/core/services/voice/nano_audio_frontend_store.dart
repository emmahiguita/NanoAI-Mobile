import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Almacén bajo demanda de modelos neuronales MIT para limpieza de voz y VAD.
///
/// QUÉ HACE:
/// Descarga y cachea localmente `silero_vad.onnx` (~1.8 MB, MIT) y `gtcrn_simple.onnx`
/// (~530 KB, MIT) desde los releases oficiales de `k2-fsa/sherpa-onnx`.
///
/// CÓMO FUNCIONA:
/// Escribe primero en archivo temporal `.tmp` y realiza `rename` atómico para evitar
/// modelos corruptos si se corta la red. Nunca bloquea la UI ni falla si no hay internet.
///
/// POR QUÉ EXISTE:
/// Permite habilitar denoising neuronal (GTCRN) y detección de voz humana (Silero VAD)
/// sin inflar el tamaño base del APK (< 115 líneas, SRP).
class NanoAudioFrontendStore {
  NanoAudioFrontendStore._();
  static final NanoAudioFrontendStore instance = NanoAudioFrontendStore._();

  static const String _sileroUrl =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/silero_vad.onnx';
  static const String _gtcrnUrl =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/speech-enhancement-models/gtcrn_simple.onnx';
  static const int _minModelBytes = 50 * 1024;

  String? sileroPath;
  String? gtcrnPath;
  Future<void>? _downloading;

  /// Comprueba si los archivos locales ya existen y son válidos en disco.
  Future<bool> checkReady() async {
    final dir = await _modelsDir();
    final silero = File('${dir.path}${Platform.pathSeparator}silero_vad.onnx');
    final gtcrn = File('${dir.path}${Platform.pathSeparator}gtcrn_simple.onnx');
    if (await _isValid(silero)) sileroPath = silero.path;
    if (await _isValid(gtcrn)) gtcrnPath = gtcrn.path;
    return sileroPath != null || gtcrnPath != null;
  }

  /// Dispara la descarga silenciosa en segundo plano si falta alguno de los dos modelos.
  Future<void> ensureDownloaded() {
    return _downloading ??= _downloadMissing().whenComplete(() {
      _downloading = null;
    });
  }

  Future<void> _downloadMissing() async {
    final dir = await _modelsDir();
    if (!await dir.exists()) await dir.create(recursive: true);

    final silero = File('${dir.path}${Platform.pathSeparator}silero_vad.onnx');
    final gtcrn = File('${dir.path}${Platform.pathSeparator}gtcrn_simple.onnx');

    if (!await _isValid(silero)) {
      if (await _downloadAtomic(_sileroUrl, silero)) sileroPath = silero.path;
    } else {
      sileroPath = silero.path;
    }

    if (!await _isValid(gtcrn)) {
      if (await _downloadAtomic(_gtcrnUrl, gtcrn)) gtcrnPath = gtcrn.path;
    } else {
      gtcrnPath = gtcrn.path;
    }
  }

  Future<bool> _downloadAtomic(String url, File target) async {
    final tmp = File('${target.path}.tmp');
    final client = http.Client();
    try {
      final resp = await client.get(Uri.parse(url)).timeout(const Duration(seconds: 35));
      if (resp.statusCode < 200 || resp.statusCode >= 300 || resp.bodyBytes.length < _minModelBytes) {
        return false;
      }
      await tmp.writeAsBytes(resp.bodyBytes, flush: true);
      if (await target.exists()) await target.delete();
      await tmp.rename(target.path);
      debugPrint('[audio_frontend] descargado ${target.uri.pathSegments.last} (${resp.bodyBytes.length} B)');
      return true;
    } catch (e) {
      debugPrint('[audio_frontend] descarga diferida (${target.uri.pathSegments.last}): $e');
      if (await tmp.exists()) await tmp.delete().catchError((_) => tmp);
      return false;
    } finally {
      client.close();
    }
  }

  Future<bool> _isValid(File file) async =>
      await file.exists() && (await file.length()) >= _minModelBytes;

  Future<Directory> _modelsDir() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}${Platform.pathSeparator}models${Platform.pathSeparator}audio_frontend');
  }
}
