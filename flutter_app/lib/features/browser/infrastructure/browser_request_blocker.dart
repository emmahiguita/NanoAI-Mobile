import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../domain/browser_privacy_shield_rules.dart';
import 'browser_brave_bindings.dart';
import 'browser_data_saver_blocker.dart';
import 'browser_network_address_guard.dart';
import 'browser_resource_replacements.dart';

/// Intercepta subrecursos Android antes de descargarlos y aplica ahorro real y Escudos.
abstract final class BrowserRequestBlocker {
  /// Omite medios adaptativos y aplica por separado anti-SSRF, ahorro y reglas de Escudos.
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

    // Bloquea subrecursos hacia loopback/LAN no autorizados (defensa DNS rebinding / SSRF).
    if (!BrowserNetworkAddressGuard.evaluateHttpTarget(uri).isAllowed) {
      onBlocked();
      return WebResourceResponse(statusCode: 403, reasonPhrase: 'Blocked by Nano Firewall');
    }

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
    // Fast-pass O(1) para CDNs estáticos y endpoints esenciales de navegación/reproducción YouTube (evita FFI en scroll/música).
    if (_isTrustedMediaAssetHost(uri.host) || _isFastPassYouTubeCore(uri)) {
      return null;
    }
    if (_isFacebookSdkAsset(uri)) return null;
    // Fast-path en memoria para evitar 4 asignaciones UTF-8 FFI en dominios conocidos.
    if (BrowserPrivacyShieldRules.isBlockedHost(uri.host)) {
      onBlocked();
      return BrowserResourceReplacements.buildResponse(
        uri,
        classifyKind(request, uri),
        pageUrl: pageUrl,
      );
    }
    final kind = classifyKind(request, uri);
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
    return BrowserResourceReplacements.buildResponse(uri, kind, pageUrl: pageUrl);
  }

  static const Set<String> _trustedAssetHosts = {
    'i.ytimg.com',
    'i9.ytimg.com',
    's.ytimg.com',
    'yt3.ggpht.com',
    'yt3.googleusercontent.com',
    'fonts.gstatic.com',
    'fonts.googleapis.com',
    'jnn-pa.googleapis.com',
    'abs.twimg.com',
    'pbs.twimg.com',
  };

  /// Permite en O(1) miniaturas, fuentes y BotGuard/PoToken de YouTube sin cruzar FFI.
  static bool _isTrustedMediaAssetHost(String host) =>
      _trustedAssetHosts.contains(host.toLowerCase());

  /// Omite FFI en rutas críticas de reproducción, BotGuard y JS de YouTube Desktop.
  static bool _isFastPassYouTubeCore(Uri uri) {
    final host = uri.host.toLowerCase();
    final p = uri.path;
    if ((host == 'www.google.com' || host == 'google.com') &&
        p.startsWith('/js/th/')) {
      return true;
    }
    if (host != 'youtube.com' && !host.endsWith('.youtube.com')) return false;
    return p.startsWith('/youtubei/v1/next') ||
        p.startsWith('/youtubei/v1/browse') ||
        p.startsWith('/youtubei/v1/search') ||
        p.startsWith('/youtubei/v1/guide') ||
        (p.startsWith('/youtubei/v1/player') && !p.contains('ad_break')) ||
        p.startsWith('/s/player/') ||
        p.startsWith('/s/desktop/') ||
        p.startsWith('/s/_/ytmainappweb/') ||
        p.startsWith('/api/stats/playback') ||
        p.startsWith('/api/stats/watchtime') ||
        p.startsWith('/api/timedtext') ||
        p.startsWith('/yts/');
  }

  /// Expone el fast-pass de segmentos MSE y miniaturas estáticas `/vi/` para saltar lecturas Riverpod.
  static bool isFastPassMediaChunk(Uri uri) {
    if (_isStreamingMediaChunk(uri)) return true;
    final host = uri.host.toLowerCase();
    return (host == 'i.ytimg.com' || host == 'i9.ytimg.com') &&
        uri.path.startsWith('/vi/');
  }

  /// Evita cruzar FFI/JNI en cada segmento de audio/vídeo permitido.
  static bool _isStreamingMediaChunk(Uri uri) {
    final host = uri.host.toLowerCase();
    return (host == 'googlevideo.com' || host.endsWith('.googlevideo.com')) &&
        uri.path.contains('/videoplayback');
  }

  /// Permite el SDK de Facebook (login/comentarios); el píxel sigue bloqueado.
  static bool _isFacebookSdkAsset(Uri uri) {
    if (uri.host.toLowerCase() != 'connect.facebook.net') return false;
    final path = uri.path.toLowerCase();
    return path.endsWith('/sdk.js') || path.endsWith('/all.js') ||
        path.endsWith('/sdk/debug.js');
  }

  /// Lee un header sin asignar un mapa nuevo por cada petición de red.
  static String? _headerValue(Map<String, String>? headers, String target) {
    if (headers == null || headers.isEmpty) return null;
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == target) return entry.value.toLowerCase();
    }
    return null;
  }

  /// Usa metadatos Fetch cuando existen; prioriza flujos de vídeo/audio MSE (YouTube).
  static String classifyKind(WebResourceRequest request, Uri uri) {
    final headers = request.headers;
    final path = uri.path.toLowerCase();
    final query = uri.query.toLowerCase();
    // Los segmentos MSE (googlevideo/videoplayback o mime=video/audio) llegan con sec-fetch-dest=empty.
    if (_isStreamingMediaChunk(uri) ||
        query.contains('mime=video') ||
        query.contains('mime=audio')) {
      return 'media';
    }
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
    if (const {
      'mp4', 'webm', 'm3u8', 'm4s', 'mp3', 'm4a', 'aac', 'ogg', 'opus', 'wav', 'ts',
    }.contains(extension)) {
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
