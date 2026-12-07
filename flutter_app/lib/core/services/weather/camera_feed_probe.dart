// QUÉ HACE: Utilidades de red y sniffing de bytes para auditar cámaras.
// CÓMO FUNCIONA: Descarga con presupuesto, reconoce HLS/MP4 e imágenes por
// firma binaria (sin confiar solo en el Content-Type) y compara huellas.
// POR QUÉ: Separar estas ayudas mantiene el verificador bajo el límite de 199
// líneas y permite reutilizarlas desde la CLI de auditoría.
library;

import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Primitivas puras (sin Flutter) para comprobar una fuente de cámara.
abstract final class CameraFeedProbe {
  /// Petición GET acotada; devuelve null ante error, timeout o status ≥ 400.
  static Future<http.Response?> fetch(
    http.Client client,
    String url,
    Duration budget,
  ) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (!uri.isScheme('https') && !uri.isScheme('http'))) return null;
    try {
      final response = await client.get(uri, headers: {
        'User-Agent': 'NanoAI-Mobile/1.0 (camera verify)',
        'Accept': '*/*',
      }).timeout(budget);
      if (response.statusCode < 200 || response.statusCode >= 400) return null;
      return response;
    } on Object {
      return null;
    }
  }

  /// Detecta una lista HLS por tipo MIME o por cabecera `#EXTM3U`.
  static bool isPlaylist(String type, Uint8List body) {
    if (type.contains('mpegurl') || type.contains('x-mpegurl')) return true;
    if (body.length < 7) return false;
    return String.fromCharCodes(body.take(7)).startsWith('#EXTM3U');
  }

  /// MP4/WebM por MIME o por caja `ftyp`/`webm` en la cabecera.
  static bool isVideo(String type, Uint8List body) {
    if (type.startsWith('video/')) return true;
    if (body.length <= 12) return false;
    final tag = String.fromCharCodes(body.sublist(4, 12));
    return tag.startsWith('ftyp') || tag.startsWith('webm');
  }

  /// JPEG, PNG, GIF, WebP o BMP por firma; el MIME es una pista, no la prueba.
  static bool isImage(String type, Uint8List body) {
    if (type.startsWith('image/')) return true;
    if (body.length < 2) return false;
    if (body[0] == 0xFF && body[1] == 0xD8) return true; // JPEG
    if (body[0] == 0x89 && body.length > 1 && body[1] == 0x50) return true; // PNG
    if (body[0] == 0x47 && body.length > 1 && body[1] == 0x49) return true; // GIF
    if (body.length > 4 && String.fromCharCodes(body.sublist(0, 4)) == 'RIFF') return true; // WebP
    return body[0] == 0x42 && body.length > 1 && body[1] == 0x4D; // BMP
  }

  /// Huella FNV-1a completa: dos fotos grandes rara vez difieren solo en cabecera.
  static bool sameBytes(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    var hashA = 0x811C9DC5;
    var hashB = 0x811C9DC5;
    for (var i = 0; i < a.length; i++) {
      hashA = ((hashA ^ a[i]) * 0x01000193) & 0xFFFFFFFF;
      hashB = ((hashB ^ b[i]) * 0x01000193) & 0xFFFFFFFF;
    }
    return hashA == hashB;
  }
}
