// sky_photo_analyzer.dart — Analizador visual determinista y cambio temporal de cámaras SIATA.
// QUÉ HACE: Descarga el JPEG más reciente de la cámara, clasifica cobertura nubosa real (RGB)
//           y calcula el % de cambio visual temporal (`absdiff`) respecto al cuadro previo.
// CÓMO FUNCIONA: Decodifica vía `dart:ui` (ancho 96 px), excluye barra superior de hora en
//                panorámicas (10% superior) y edificios periféricos en FishEye (radio 0.30),
//                detecta brillo solar directo para evitar falsos positivos de tormenta y libera
//                siempre `Codec`/`Image` en `finally`.
// POR QUÉ EXISTE: Visión computacional ligera sin OpenCV/FFmpeg ni LLM (< 165 líneas).
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:http/http.dart' as http;

/// Diagnóstico visual determinista calculado directamente sobre los píxeles de la cámara.
class SkyVisualDiagnosis {
  const SkyVisualDiagnosis({
    required this.label,
    required this.cloudCoverPct,
    required this.blueSkyPct,
    required this.darkCloudPct,
    required this.isNight,
    this.visualChangePct,
  });

  final String label;
  final int cloudCoverPct;
  final int blueSkyPct;
  final int darkCloudPct;
  final bool isNight;
  final double? visualChangePct;

  Map<String, dynamic> toJson() => {
    'label': label,
    'cloudCoverPct': cloudCoverPct,
    'blueSkyPct': blueSkyPct,
    'darkCloudPct': darkCloudPct,
    'isNight': isNight,
    'visualChangePct': visualChangePct,
  };
}

/// Motor de análisis visual RGB + cambio temporal calibrado sobre cámaras reales del Valle de Aburrá.
abstract final class SkyPhotoAnalyzer {
  static final Map<String, Uint8List> _prevLuma = <String, Uint8List>{};
  static final Map<String, ({Uint8List bytes, DateTime at})> _jpegCache = {};

  /// Devuelve el último JPEG ya descargado en RAM (< 60 s) para pintar sin doble descarga.
  static Uint8List? cachedBytesFor(String url) {
    final entry = _jpegCache[url];
    if (entry == null) return null;
    if (DateTime.now().difference(entry.at).inSeconds > 60) {
      _jpegCache.remove(url);
      return null;
    }
    return entry.bytes;
  }

  static Future<SkyVisualDiagnosis?> analyzeUrl(
    http.Client client,
    String url, {
    required String kind,
  }) async {
    try {
      final resp = await client.get(Uri.parse(url)).timeout(const Duration(seconds: 3));
      if (resp.statusCode != 200 || resp.bodyBytes.length < 1024) return null;
      if (_jpegCache.length >= 6 && !_jpegCache.containsKey(url)) {
        _jpegCache.remove(_jpegCache.keys.first);
      }
      _jpegCache[url] = (bytes: resp.bodyBytes, at: DateTime.now());
      return analyzeBytes(resp.bodyBytes, kind: kind, cacheKey: url);
    } on Object {
      return null;
    }
  }

  static Future<SkyVisualDiagnosis?> analyzeBytes(
    Uint8List bytes, {
    required String kind,
    String? cacheKey,
  }) async {
    ui.Codec? codec;
    ui.FrameInfo? frame;
    try {
      codec = await ui.instantiateImageCodec(bytes, targetWidth: 96);
      frame = await codec.getNextFrame();
      final img = frame.image;
      final byteData = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (byteData == null) return null;
      return _classifyRgba(byteData.buffer.asUint8List(), img.width, img.height, kind, cacheKey);
    } on Object {
      return null;
    } finally {
      frame?.image.dispose();
      codec?.dispose();
    }
  }

  static double? _computeTemporalDiff(String? key, Uint8List curr) {
    if (key == null || curr.isEmpty) return null;
    final prev = _prevLuma[key];
    if (_prevLuma.length >= 12 && !_prevLuma.containsKey(key)) {
      _prevLuma.remove(_prevLuma.keys.first);
    }
    _prevLuma[key] = curr;
    if (prev == null || prev.length != curr.length) return null;
    var changed = 0;
    for (var i = 0; i < curr.length; i++) {
      if ((curr[i] - prev[i]).abs() > 20) changed++;
    }
    return double.parse((changed * 100.0 / curr.length).toStringAsFixed(1));
  }

  static SkyVisualDiagnosis? _classifyRgba(
    Uint8List rgba,
    int w,
    int h,
    String kind,
    String? cacheKey,
  ) {
    final cx = w / 2.0, cy = h / 2.0;
    final r2 = math.pow(math.min(w, h) * 0.30, 2).toDouble();
    final isFisheye = kind == 'fisheye';
    final topSkip = isFisheye ? 0 : (h * 0.10).round();
    int total = 0, blue = 0, darkCloud = 0, brightCloud = 0, sun = 0;
    double lumSum = 0;
    final lumaSamples = <int>[];

    for (var y = topSkip; y < h; y++) {
      if (!isFisheye && y >= h * 0.42) break;
      for (var x = 0; x < w; x++) {
        if (isFisheye) {
          final dx = x - cx, dy = y - cy;
          if (dx * dx + dy * dy > r2) continue;
        }
        final i = (y * w + x) * 4;
        final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
        final lumaByte = (0.299 * r + 0.587 * g + 0.114 * b).round().clamp(0, 255);
        final lum = lumaByte / 255.0;
        final maxC = math.max(r, math.max(g, b));
        final minC = math.min(r, math.min(g, b));
        final sat = maxC == 0 ? 0.0 : (maxC - minC) / maxC;
        total++;
        lumSum += lum;
        lumaSamples.add(lumaByte);

        if (lum > 0.92) {
          sun++;
        } else if (sat >= 0.20 && b > r + 14 && b > g + 4 && lum > 0.16) {
          blue++;
        } else if (sat < 0.20 && lum >= 0.14 && lum < 0.45) {
          darkCloud++;
        } else if (sat < 0.22 && lum >= 0.45) {
          brightCloud++;
        }
      }
    }
    if (total == 0) return null;
    final diffPct = _computeTemporalDiff(cacheKey, Uint8List.fromList(lumaSamples));
    final meanLum = lumSum / total;
    final sunPct = sun * 100.0 / total;
    final bluePct = (blue * 100 / total).round();
    final darkPct = (darkCloud * 100 / total).round();
    final cloudPct = ((darkCloud + brightCloud) * 100 / total).round().clamp(0, 100);

    if (meanLum < 0.14) {
      return SkyVisualDiagnosis(
        label: 'Escena nocturna (poca luz · referencia satelital IR)',
        cloudCoverPct: cloudPct, blueSkyPct: bluePct, darkCloudPct: darkPct, isNight: true, visualChangePct: diffPct,
      );
    }
    final baseLbl = sunPct >= 0.8
        ? 'Sol visible con nubosidad parcial (brillo solar directo)'
        : (meanLum < 0.45 && darkPct >= 45)
            ? 'Nubosidad densa oscura ($cloudPct% cubierto · señal de lluvia)'
            : (cloudPct >= 75
                  ? 'Cielo cubierto ($cloudPct% nubes grises)'
                  : (cloudPct >= 35
                        ? 'Nubosidad parcial ($cloudPct% nubes · $bluePct% cielo azul)'
                        : 'Cielo mayormente despejado ($bluePct% cielo azul)'));
    final lbl = (diffPct != null && diffPct >= 1.0) ? '$baseLbl · cambio $diffPct%' : baseLbl;
    return SkyVisualDiagnosis(
      label: lbl, cloudCoverPct: cloudPct, blueSkyPct: bluePct, darkCloudPct: darkPct, isNight: false, visualChangePct: diffPct,
    );
  }
}
