import 'dart:typed_data';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Evita tráfico especulativo, fuentes web pesadas y vistas previas antes de transferirlos.
abstract final class BrowserDataSaverBlocker {
  /// Devuelve una respuesta local solo para recursos prescindibles reconocidos.
  static WebResourceResponse? intercept(
    WebResourceRequest request, {
    required Uri uri,
    required bool dataSaver,
    required bool musicMode,
  }) {
    final host = uri.host.toLowerCase();
    final path = uri.path;
    if (host == 'googlevideo.com' || host.endsWith('.googlevideo.com')) {
      return null;
    }

    final lowerPath = path.toLowerCase();
    // Bloquea siempre telemetría de fondo y sprites hover de YouTube: ahorra Wi-Fi/CPU sin afectar vídeo ni audio.
    if (_isBackgroundTelemetryPath(lowerPath)) return _noContent();
    final ytImage = host == 'ytimg.com' || host.endsWith('.ytimg.com');
    if (ytImage && (path.startsWith('/sb/') || path.startsWith('/an_webp/'))) {
      return _noContent();
    }

    if (dataSaver) {
      if (_isHeavyFontPath(lowerPath) || lowerPath.endsWith('.gif')) {
        return _noContent();
      }
      for (final header in request.headers?.entries ??
          const <MapEntry<String, String>>[]) {
        final name = header.key.toLowerCase();
        final value = header.value.toLowerCase();
        if (name == 'sec-fetch-dest' && (value == 'font' || value == 'report')) {
          return _noContent();
        }
        if (name == 'accept' &&
            (value.startsWith('font/') || value.contains('application/font'))) {
          return _noContent();
        }
        if (name != 'sec-purpose' && name != 'purpose' && name != 'x-moz') {
          continue;
        }
        if (value.contains('prefetch') || value.contains('prerender')) {
          return _noContent();
        }
      }
    }
    return null;
  }

  static bool _isHeavyFontPath(String lowerPath) =>
      lowerPath.endsWith('.woff2') ||
      lowerPath.endsWith('.woff') ||
      lowerPath.endsWith('.ttf') ||
      lowerPath.endsWith('.otf') ||
      lowerPath.endsWith('.eot');

  static bool _isBackgroundTelemetryPath(String lowerPath) =>
      lowerPath.contains('/youtubei/v1/log_event') ||
      lowerPath.contains('/api/stats/qoe') ||
      lowerPath.contains('/generate_204') ||
      lowerPath.contains('/pcs/activeview') ||
      lowerPath.contains('/csp-report');

  /// Marca la respuesta como temporal para que la opción pueda revertirse.
  static WebResourceResponse _noContent() => WebResourceResponse(
    data: Uint8List(0),
    contentType: 'text/plain',
    statusCode: 204,
    reasonPhrase: 'No Content',
    headers: const {'Cache-Control': 'no-store'},
  );
}
