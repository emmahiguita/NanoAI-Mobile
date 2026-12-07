import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../performance/nano_device_performance_tier.dart';

/// Almacén adaptativo por RAM de modelos Whisper INT8 (`sherpa_onnx`) por streaming directo.
///
/// QUÉ HACE:
/// Selecciona y descarga en streaming directo (sin descomprimir `.tar.bz2` en RAM) el modelo
/// óptimo según la memoria física real del teléfono detectada por [NanoDevicePerformanceTier]:
/// - `<= 1.8 GB` RAM (`isExtremeLowRam`): no carga ONNX local (0 MB RAM; usa Cloud + STT nativo).
/// - `2.0 – 4.5 GB` RAM (`isLowRam`): usa `whisper-tiny` INT8 (~103 MB, liviano y seguro anti-OOM).
/// - `> 4.5 GB` RAM (`mid` / `high`): usa `whisper-base` INT8 (~161 MB, alta precisión en español).
///
/// CÓMO FUNCIONA:
/// Descarga archivo por archivo (`encoder.int8.onnx`, `decoder.int8.onnx`, `tokens.txt`) desde
/// HuggingFace escribiendo cada chunk HTTP directo a disco (`< 1 MB` de pico en memoria RAM).
///
/// POR QUÉ EXISTE:
/// Garantiza cero cierres por falta de memoria (`OutOfMemoryError`) en cualquier gama (< 185 líneas).
class NanoWhisperModelStore {
  NanoWhisperModelStore._();
  static final NanoWhisperModelStore instance = NanoWhisperModelStore._();

  static const String _hfBase =
      'https://huggingface.co/csukuangfj/sherpa-onnx-whisper-base/resolve/main';
  static const String _hfTiny =
      'https://huggingface.co/csukuangfj/sherpa-onnx-whisper-tiny/resolve/main';
  static const String _baseFolder = 'sherpa-onnx-whisper-base';
  static const String _tinyFolder = 'sherpa-onnx-whisper-tiny';

  final ValueNotifier<double> downloadProgress = ValueNotifier<double>(0.0);

  String? encoderPath;
  String? decoderPath;
  String? tokensPath;
  Future<bool>? _inFlight;

  bool get isReady => encoderPath != null && decoderPath != null && tokensPath != null;

  bool get _preferTinyForRam {
    final tier = NanoDevicePerformanceTier.instance;
    return tier.isLowRam;
  }

  /// Comprueba si el modelo acorde a la RAM del dispositivo está listo en almacenamiento.
  Future<bool> checkReady() async {
    await NanoDevicePerformanceTier.instance.init();
    if (NanoDevicePerformanceTier.instance.isExtremeLowRam) return false;
    try {
      final support = await getApplicationSupportDirectory();
      final targetFolder = _preferTinyForRam ? _tinyFolder : _baseFolder;
      final targetDir = Directory('${support.path}/asr_models/$targetFolder');
      if (await _populateIfValid(targetDir)) {
        downloadProgress.value = 1.0;
        return true;
      }
      if (!_preferTinyForRam) {
        final fallbackTiny = Directory('${support.path}/asr_models/$_tinyFolder');
        if (await _populateIfValid(fallbackTiny)) {
          unawaited(ensureDownloaded());
          return true;
        }
      }
    } catch (_) {}
    return isReady;
  }

  Future<bool> _populateIfValid(Directory dir) async {
    if (!await dir.exists()) return false;
    final enc = File('${dir.path}/encoder.int8.onnx');
    final dec = File('${dir.path}/decoder.int8.onnx');
    final tok = File('${dir.path}/tokens.txt');
    if (await enc.exists() &&
        await dec.exists() &&
        await tok.exists() &&
        await enc.length() > 1024 * 1024 &&
        await dec.length() > 1024 * 1024 &&
        await tok.length() > 1024) {
      encoderPath = enc.path;
      decoderPath = dec.path;
      tokensPath = tok.path;
      return true;
    }
    return false;
  }

  /// Descarga en segundo plano los 3 artefactos INT8 por streaming directo sin pico de RAM.
  Future<bool> ensureDownloaded() async {
    await NanoDevicePerformanceTier.instance.init();
    if (NanoDevicePerformanceTier.instance.isExtremeLowRam) return false;
    final running = _inFlight;
    if (running != null) return running;
    final future = _downloadStreamingFiles();
    _inFlight = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlight, future)) _inFlight = null;
    }
  }

  Future<bool> _downloadStreamingFiles() async {
    final useTiny = _preferTinyForRam;
    final prefix = useTiny ? 'tiny' : 'base';
    final repoUrl = useTiny ? _hfTiny : _hfBase;
    final folder = useTiny ? _tinyFolder : _baseFolder;
    final client = http.Client();

    try {
      final support = await getApplicationSupportDirectory();
      final dir = Directory('${support.path}/asr_models/$folder');
      if (!await dir.exists()) await dir.create(recursive: true);
      if (await _populateIfValid(dir)) return true;

      final files = <(String, String, double, double, int)>[
        ('$repoUrl/$prefix-encoder.int8.onnx', '${dir.path}/encoder.int8.onnx', 0.0, 0.22, 1024 * 1024),
        ('$repoUrl/$prefix-decoder.int8.onnx', '${dir.path}/decoder.int8.onnx', 0.22, 0.97, 1024 * 1024),
        ('$repoUrl/$prefix-tokens.txt', '${dir.path}/tokens.txt', 0.97, 1.0, 1024),
      ];

      for (final (url, targetPath, pStart, pEnd, minBytes) in files) {
        final ok = await _streamToFile(client, url, targetPath, pStart, pEnd, minBytes);
        if (!ok) return isReady;
      }

      final ready = await _populateIfValid(dir);
      if (ready) {
        downloadProgress.value = 1.0;
        if (!useTiny) {
          final oldTiny = Directory('${support.path}/asr_models/$_tinyFolder');
          if (await oldTiny.exists()) unawaited(oldTiny.delete(recursive: true));
        }
        debugPrint('[whisper_stt] modelo $folder listo (streaming cero-OOM)');
      }
      return ready;
    } catch (e) {
      debugPrint('[whisper_stt] descarga diferida: $e');
      return isReady;
    } finally {
      client.close();
    }
  }

  Future<bool> _streamToFile(
    http.Client client,
    String url,
    String targetPath,
    double minP,
    double maxP,
    int minBytes,
  ) async {
    final finalFile = File(targetPath);
    // V19: exigir el tamaño mínimo real del artefacto; un final truncado (>2KB)
    // dejaba el STT local muerto para siempre sin reintento.
    if (await finalFile.exists() && await finalFile.length() >= minBytes) return true;
    final partFile = File('$targetPath.part');
    IOSink? sink;
    try {
      final req = http.Request('GET', Uri.parse(url));
      final res = await client.send(req).timeout(const Duration(seconds: 40));
      if (res.statusCode < 200 || res.statusCode >= 300) return false;
      final total = res.contentLength ?? 0;
      var received = 0;
      sink = partFile.openWrite();
      await for (final chunk in res.stream.timeout(const Duration(seconds: 25))) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          downloadProgress.value = (minP + (received / total) * (maxP - minP)).clamp(0.0, 0.99);
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;
      // V19: descarga incompleta (corte de red) nunca se da por válida.
      if ((total > 0 && received != total) || received < minBytes) {
        try { if (await partFile.exists()) await partFile.delete(); } catch (_) {}
        return false;
      }
      await partFile.rename(targetPath);
      return true;
    } catch (_) {
      try { await sink?.close(); } catch (_) {}
      try { if (await partFile.exists()) await partFile.delete(); } catch (_) {}
      return false;
    }
  }
}
