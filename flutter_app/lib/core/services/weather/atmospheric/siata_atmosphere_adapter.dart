// siata_atmosphere_adapter.dart — Puente entre barridos SIATA y el motor atmosférico.
//
// QUÉ HACE: Decodifica los cuadros WebP `data:` que ya persiste
// `SiataReflectivityFeed` y los convierte en mallas de intensidad relativa.
// CÓMO FUNCIONA: `dart:ui` decodifica a ancho fijo (por defecto 96 px) y la
// luminancia del píxel se normaliza a 0..1.
// POR QUÉ EXISTE: Permite movimiento y advección reales sin OpenCV ni Python.
// LÍMITE HONESTO: el geoportal no publica la paleta oficial dBZ; por eso la
// malla es intensidad relativa, no reflectividad calibrada. Las relaciones Z–R
// solo se aplican cuando la fuente entrega dBZ reales.

import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'atmosphere_grid.dart';

/// Adaptador de cuadros radar SIATA (WebP en data URI) a mallas numéricas.
abstract final class SiataAtmosphereAdapter {
  /// Convierte un `data:image/webp;base64,...` en malla de intensidad 0..1.
  /// Devuelve `null` si el cuadro no se puede decodificar.
  static Future<AtmosphereGrid?> fromDataUri(
    String dataUri, {
    int targetWidth = 96,
  }) async {
    final bytes = _decodeDataUri(dataUri);
    if (bytes == null) return null;
    ui.Codec? codec;
    ui.Image? image;
    try {
      codec = await ui.instantiateImageCodec(bytes, targetWidth: targetWidth);
      final frame = await codec.getNextFrame();
      image = frame.image;
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) return null;
      return _luminanceGrid(data.buffer.asUint8List(), image.width, image.height);
    } catch (_) {
      return null;
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }

  /// Convierte la lista de cuadros del feed, conservando solo los decodificables
  /// y su orden temporal (del más antiguo al más reciente).
  static Future<List<AtmosphereGrid>> fromFrames(
    List<Map<String, String>> frames, {
    int targetWidth = 96,
    int maxFrames = 4,
  }) async {
    final start = frames.length > maxFrames ? frames.length - maxFrames : 0;
    final grids = <AtmosphereGrid>[];
    for (var i = start; i < frames.length; i++) {
      final uri = frames[i]['image'];
      if (uri == null || uri.isEmpty) continue;
      final grid = await fromDataUri(uri, targetWidth: targetWidth);
      if (grid != null) grids.add(grid);
    }
    return grids;
  }

  /// Extrae bytes de un data URI base64 validando el prefijo esperado.
  static Uint8List? _decodeDataUri(String dataUri) {
    final comma = dataUri.indexOf(',');
    if (comma <= 0 || !dataUri.startsWith('data:image/')) return null;
    final header = dataUri.substring(0, comma);
    if (!header.contains('base64')) return null;
    try {
      return base64Decode(dataUri.substring(comma + 1));
    } on FormatException {
      return null;
    }
  }

  /// Luminancia ITU-R BT.601 normalizada premultiplicada por alpha (`a/255`).
  /// Píxeles transparentes de cielo despejado en WebP de SIATA deben valer `0.0`.
  static AtmosphereGrid _luminanceGrid(Uint8List rgba, int width, int height) {
    final values = Float64List(width * height);
    for (var i = 0; i < values.length; i++) {
      final offset = i * 4;
      final a = rgba[offset + 3];
      if (a == 0) {
        values[i] = 0.0;
        continue;
      }
      final r = rgba[offset];
      final g = rgba[offset + 1];
      final b = rgba[offset + 2];
      values[i] = ((0.299 * r + 0.587 * g + 0.114 * b) / 255) * (a / 255);
    }
    return AtmosphereGrid(width: width, height: height, values: values);
  }
}
