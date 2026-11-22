import 'dart:typed_data';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Evita tráfico especulativo y vistas previas en Android antes de transferirlo.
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

    if (dataSaver) {
      for (final header in request.headers?.entries ??
          const <MapEntry<String, String>>[]) {
        final name = header.key.toLowerCase();
        if (name != 'sec-purpose' && name != 'purpose') continue;
        final purpose = header.value.toLowerCase();
        if (purpose.contains('prefetch') || purpose.contains('prerender')) {
          return _noContent();
        }
      }
    }

    if (dataSaver || musicMode) {
      final ytImage = host == 'ytimg.com' || host.endsWith('.ytimg.com');
      if (ytImage && (path.startsWith('/sb/') || path.startsWith('/an_webp/'))) {
        return _noContent();
      }
    }
    return null;
  }

  /// Marca la respuesta como temporal para que la opción pueda revertirse.
  static WebResourceResponse _noContent() => WebResourceResponse(
    data: Uint8List(0),
    contentType: 'text/plain',
    statusCode: 204,
    reasonPhrase: 'No Content',
    headers: const {'Cache-Control': 'no-store'},
  );
}
