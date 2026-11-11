import 'dart:typed_data';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../domain/browser_privacy_shield_rules.dart';
import 'browser_brave_bindings.dart';

/// Intercepta subrecursos Android antes de descargarlos; nunca realiza peticiones.
abstract final class BrowserRequestBlocker {
  /// Respeta excepciones del sitio y devuelve bytes vacíos solo tras un bloqueo.
  static WebResourceResponse? intercept(
    WebResourceRequest request, {
    required String pageUrl,
    required bool enabled,
    required void Function() onBlocked,
  }) {
    if (!enabled || request.isForMainFrame == true) return null;
    final uri = request.url.uriValue;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    final blocked =
        BrowserBraveBindings.blocks(
          uri.toString(),
          pageUrl,
          _kind(request),
          request.method ?? 'GET',
        ) ??
        BrowserPrivacyShieldRules.shouldBlockUrl(uri);
    if (!blocked) return null;
    onBlocked();
    return WebResourceResponse(
      data: Uint8List(0),
      contentType: 'text/plain',
      contentEncoding: 'utf-8',
      statusCode: 204,
      reasonPhrase: 'No Content',
      headers: {'Cache-Control': 'no-store'},
    );
  }

  /// Usa metadatos Fetch cuando existen; WebView no expone siempre el iniciador.
  static String _kind(WebResourceRequest request) {
    final headers = {
      for (final entry in (request.headers ?? <String, String>{}).entries)
        entry.key.toLowerCase(): entry.value.toLowerCase(),
    };
    final destination = headers['sec-fetch-dest'];
    const types = {
      'script': 'script',
      'worker': 'script',
      'sharedworker': 'script',
      'style': 'stylesheet',
      'image': 'image',
      'font': 'font',
      'audio': 'media',
      'video': 'media',
      'iframe': 'subdocument',
      'frame': 'subdocument',
      'document': 'document',
      'empty': 'xmlhttprequest',
    };
    if (types.containsKey(destination)) return types[destination]!;
    final path = request.url.uriValue.path.toLowerCase();
    final extension = path.split('.').last;
    if (const {'js', 'mjs'}.contains(extension)) return 'script';
    if (extension == 'css') return 'stylesheet';
    if (const {
      'png',
      'jpg',
      'jpeg',
      'gif',
      'webp',
      'svg',
      'ico',
      'avif',
    }.contains(extension)) {
      return 'image';
    }
    if (const {'woff', 'woff2', 'ttf', 'otf'}.contains(extension)) {
      return 'font';
    }
    if (const {'mp4', 'webm', 'm3u8', 'mp3', 'm4a', 'ts'}.contains(extension)) {
      return 'media';
    }
    if (headers['accept']?.contains('application/json') == true ||
        path.contains('/youtubei/v1/')) {
      return 'xmlhttprequest';
    }
    return 'other';
  }
}
