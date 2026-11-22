import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../domain/browser_privacy_shield_rules.dart';
import 'browser_brave_bindings.dart';
import 'browser_data_saver_blocker.dart';
import 'browser_resource_replacements.dart';

/// Intercepta subrecursos Android antes de descargarlos y aplica ahorro real y Escudos.
abstract final class BrowserRequestBlocker {
  /// Omite medios adaptativos y aplica por separado ahorro y reglas de Escudos.
  static WebResourceResponse? intercept(
    WebResourceRequest request, {
    required String pageUrl,
    required bool enabled,
    required void Function() onBlocked,
    bool dataSaver = false,
    bool audioOnlyMusic = false,
    void Function()? onDataSaved,
  }) {
    if (request.isForMainFrame == true) return null;
    final uri = request.url.uriValue;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;

    if ((!enabled && !dataSaver && !audioOnlyMusic) ||
        _isStreamingMediaChunk(uri)) {
      return null;
    }
    if (dataSaver || audioOnlyMusic) {
      final savedHit = BrowserDataSaverBlocker.intercept(
        request,
        uri: uri,
        dataSaver: dataSaver,
        musicMode: audioOnlyMusic,
      );
      if (savedHit != null) {
        onDataSaved?.call();
        return savedHit;
      }
    }

    if (!enabled) return null;
    final kind = _kind(request, uri);
    final blocked =
        BrowserBraveBindings.blocks(
          uri.toString(),
          pageUrl,
          kind,
          request.method ?? 'GET',
        ) ??
        BrowserPrivacyShieldRules.shouldBlockUrl(uri);
    if (!blocked) return null;
    onBlocked();
    return BrowserResourceReplacements.buildResponse(uri, kind);
  }

  /// Evita cruzar FFI/JNI en cada segmento de audio/vídeo permitido.
  static bool _isStreamingMediaChunk(Uri uri) {
    final host = uri.host.toLowerCase();
    return (host == 'googlevideo.com' || host.endsWith('.googlevideo.com')) &&
        uri.path.contains('/videoplayback');
  }

  /// Lee un header sin asignar un mapa nuevo por cada petición de red.
  static String? _headerValue(Map<String, String>? headers, String target) {
    if (headers == null || headers.isEmpty) return null;
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == target) return entry.value.toLowerCase();
    }
    return null;
  }

  /// Usa metadatos Fetch cuando existen; WebView no expone siempre el iniciador.
  static String _kind(WebResourceRequest request, Uri uri) {
    final headers = request.headers;
    final destination = _headerValue(headers, 'sec-fetch-dest');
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
    final path = uri.path.toLowerCase();
    final extension = path.split('.').last;
    if (const {'js', 'mjs'}.contains(extension)) return 'script';
    if (extension == 'css') return 'stylesheet';
    if (const {
      'png', 'jpg', 'jpeg', 'gif', 'webp', 'svg', 'ico', 'avif',
    }.contains(extension)) {
      return 'image';
    }
    if (const {'woff', 'woff2', 'ttf', 'otf'}.contains(extension)) {
      return 'font';
    }
    if (const {'mp4', 'webm', 'm3u8', 'mp3', 'm4a', 'ts'}.contains(extension)) {
      return 'media';
    }
    if ((_headerValue(headers, 'accept')?.contains('application/json') ??
            false) ||
        path.contains('/youtubei/v1/')) {
      return 'xmlhttprequest';
    }
    return 'other';
  }
}
