// nano_sherpa_kws_model_store.dart — Almacén del modelo de Wake Word (auditoría V06).
//
// QUÉ HACE: descarga y cachea en `<appDocs>/models/kws/` el modelo KWS open-vocabulary
// de sherpa-onnx (zipformer gigaspeech 3.3M, Apache-2.0) y escribe `keywords.txt`.
// CÓMO FUNCIONA: streaming por archivo con `.tmp` + rename atómico (mismo patrón que
// `NanoAudioFrontendStore`). POR QUÉ: sin este store el wake word estaba muerto en
// instalación limpia (el motor solo buscaba archivos que nadie descargaba).
library;

import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class NanoSherpaKwsModelStore {
  NanoSherpaKwsModelStore._();
  static final NanoSherpaKwsModelStore instance = NanoSherpaKwsModelStore._();

  /// Espejo HuggingFace verificado de los artefactos del release oficial `kws-models`.
  static const String _baseUrl =
      'https://huggingface.co/mobilebytesensei/sherpa-onnx-kws-zipformer-gigaspeech-3.3M/resolve/main';

  /// (nombre remoto, nombre local, tamaño mínimo en bytes para considerarlo válido).
  static const List<(String, String, int)> _files = [
    ('encoder-epoch-12-avg-2-chunk-16-left-64.int8.onnx',
     'encoder-epoch-12-avg-2-chunk-16-left-64.int8.onnx', 4_000_000),
    ('decoder-epoch-12-avg-2-chunk-16-left-64.onnx',
     'decoder-epoch-12-avg-2-chunk-16-left-64.onnx', 900_000),
    ('joiner-epoch-12-avg-2-chunk-16-left-64.int8.onnx',
     'joiner-epoch-12-avg-2-chunk-16-left-64.int8.onnx', 120_000),
    ('tokens.txt', 'tokens.txt', 3_000),
  ];

  /// Líneas tokenizadas oficiales del release (verificadas contra el `tar.bz2` original).
  /// El modelo es English-only; para "Oye Nano" hay que regenerar tokens con
  /// `sherpa-onnx-cli text2token` y sobrescribir este archivo (decisión de producto).
  static const String _officialKeywords =
      '\u2581HE LL O \u2581WORLD\n'
      '\u2581HI \u2581GO O G LE\n'
      '\u2581HE Y \u2581S I RI\n'
      '\u2581A LE X A\n'
      '\u2581LOVE \u2581AND \u2581P E A CE\n'
      '\u2581PLAY \u2581MU S IC\n'
      '\u2581GO \u2581HOME\n'
      '\u2581HA PP Y \u2581NEW \u2581YEAR\n'
      '\u2581ME R RY \u2581 CH R IST MA S\n';

  String? encoderPath;
  String? decoderPath;
  String? joinerPath;
  String? tokensPath;
  String? keywordsPath;
  Future<bool>? _inFlight;

  bool get isReady =>
      encoderPath != null &&
      decoderPath != null &&
      joinerPath != null &&
      tokensPath != null &&
      keywordsPath != null;

  Future<Directory> _modelsDir() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}${Platform.pathSeparator}models${Platform.pathSeparator}kws');
  }

  /// Comprueba si los 4 artefactos y `keywords.txt` ya existen y son válidos en disco.
  Future<bool> checkReady() async {
    final dir = await _modelsDir();
    for (final (_, target, minBytes) in _files) {
      final f = File('${dir.path}${Platform.pathSeparator}$target');
      if (!await _isValid(f, minBytes)) return false;
    }
    final kw = File('${dir.path}${Platform.pathSeparator}keywords.txt');
    if (!await kw.exists() || await kw.length() < 10) {
      try { await kw.writeAsString(_officialKeywords, flush: true); } catch (_) { return false; }
    }
    encoderPath = File('${dir.path}${Platform.pathSeparator}${_files[0].$2}').path;
    decoderPath = File('${dir.path}${Platform.pathSeparator}${_files[1].$2}').path;
    joinerPath = File('${dir.path}${Platform.pathSeparator}${_files[2].$2}').path;
    tokensPath = File('${dir.path}${Platform.pathSeparator}${_files[3].$2}').path;
    keywordsPath = kw.path;
    return true;
  }

  /// Descarga bajo demanda; si no hay red devuelve `false` sin dejar temporales.
  Future<bool> ensureDownloaded() {
    final running = _inFlight;
    if (running != null) return running;
    final future = _downloadMissing();
    _inFlight = future;
    return future.whenComplete(() {
      if (identical(_inFlight, future)) _inFlight = null;
    });
  }

  Future<bool> _downloadMissing() async {
    final dir = await _modelsDir();
    if (!await dir.exists()) await dir.create(recursive: true);
    for (final (name, target, minBytes) in _files) {
      final f = File('${dir.path}${Platform.pathSeparator}$target');
      if (await _isValid(f, minBytes)) continue;
      if (!await _downloadAtomic('$_baseUrl/$name', f, minBytes)) return false;
    }
    return checkReady();
  }

  static Future<bool> _isValid(File f, int minBytes) async =>
      await f.exists() && await f.length() >= minBytes;

  /// Descarga a `.tmp`, valida tamaño y hace rename atómico (sin modelos corruptos).
  static Future<bool> _downloadAtomic(String url, File target, int minBytes) async {
    final client = http.Client();
    final tmp = File('${target.path}.tmp');
    IOSink? sink;
    try {
      final res = await client.send(http.Request('GET', Uri.parse(url)))
          .timeout(const Duration(seconds: 60));
      if (res.statusCode < 200 || res.statusCode >= 300) return false;
      var received = 0;
      sink = tmp.openWrite();
      await for (final chunk in res.stream.timeout(const Duration(seconds: 40))) {
        sink.add(chunk);
        received += chunk.length;
      }
      await sink.flush();
      await sink.close();
      sink = null;
      if (received < minBytes) {
        try { await tmp.delete(); } catch (_) {}
        return false;
      }
      await tmp.rename(target.path);
      return true;
    } catch (_) {
      try { await sink?.close(); } catch (_) {}
      try { if (await tmp.exists()) await tmp.delete(); } catch (_) {}
      return false;
    } finally {
      client.close();
    }
  }
}
