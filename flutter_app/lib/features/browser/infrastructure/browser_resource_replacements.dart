import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Motor de sustitución de recursos bloqueados (`Resource Replacement` estilo uBlock/Brave).
///
/// QUÉ HACE:
/// - En lugar de responder siempre 204 vacío (que provoca errores JS o dispara anti-adblock),
///   devuelve stubs seguros y ligeros según el tipo y destino del recurso bloqueado:
///   - Google Analytics / GTM -> stub `gtag`/`ga`/`dataLayer`
///   - Facebook Pixel -> stub `fbq`
///   - AdSense / GPT -> stub `googletag`/`adsbygoogle`
///   - Otros scripts -> `noopjs`, CSS -> `noopcss`, imágenes -> GIF 1x1 transparente.
///
/// CÓMO SE CONECTA:
/// - Invocado por `BrowserRequestBlocker.intercept()` cuando una petición de subrecurso es bloqueada.
abstract final class BrowserResourceReplacements {
  // GIF transparente 1x1 estándar (43 bytes) para evitar iconos de imagen rota.
  static final Uint8List _transparentGif1x1 = Uint8List.fromList(const [
    0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 0x01, 0x00, 0x01, 0x00, 0x80, 0x00,
    0x00, 0x00, 0x00, 0x00, 0xFF, 0xFF, 0xFF, 0x21, 0xF9, 0x04, 0x01, 0x00,
    0x00, 0x00, 0x00, 0x2C, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00,
    0x00, 0x02, 0x02, 0x44, 0x01, 0x00, 0x3B,
  ]);

  static final Uint8List _noopJs = Uint8List.fromList(
    utf8.encode('/* nano-shield-noop */'),
  );
  static final Uint8List _noopCss = Uint8List.fromList(
    utf8.encode('/* nano-shield-noop */'),
  );

  static final Uint8List _gtagStub = Uint8List.fromList(
    utf8.encode(
      '(function(){var n=function(){};window.dataLayer=window.dataLayer||[];'
      'window.gtag=window.gtag||n;window.ga=window.ga||function(){'
      'var a=arguments[arguments.length-1];if(typeof a==="function")try{a();}catch(_){}'
      '};window.ga.q=window.ga.q||[];window.ga.l=Date.now();})();',
    ),
  );

  static final Uint8List _fbqStub = Uint8List.fromList(
    utf8.encode(
      '(function(){var f=function(){};f.callMethod=f;f.queue=[];f.loaded=true;'
      'f.version="2.0";window.fbq=window.fbq||f;window._fbq=window._fbq||f;})();',
    ),
  );

  static final Uint8List _gptStub = Uint8List.fromList(
    utf8.encode(
      '(function(){var n=function(){return this;};var slot={addService:n,'
      'setTargeting:n,clearTargeting:n,defineSizeMapping:n,setCollapseEmptyDiv:n};'
      'var pub={addEventListener:n,enableSingleRequest:n,collapseEmptyDivs:n,'
      'refresh:n,setTargeting:n,disableInitialLoad:n};'
      'window.googletag=window.googletag||{cmd:{push:function(f){try{if(typeof f==="function")f();}catch(_){}}},'
      'apiReady:true,defineSlot:function(){return slot;},pubads:function(){return pub;},'
      'enableServices:n,display:n};window.adsbygoogle=window.adsbygoogle||[];'
      'window.adsbygoogle.loaded=true;})();',
    ),
  );

  /// Construye la respuesta sustituta adecuada para un subrecurso bloqueado.
  static WebResourceResponse buildResponse(
    Uri uri,
    String kind, {
    String? pageUrl,
  }) {
    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();
    final headers = _corsHeaders(pageUrl);

    if (kind == 'script') {
      if (host.contains('googletagmanager') ||
          host.contains('google-analytics') ||
          path.contains('analytics.js') ||
          path.contains('gtag/js')) {
        return _ok(_gtagStub, 'application/javascript', headers: headers);
      }
      if (path.contains('fbevents.js') || host.contains('connect.facebook.net')) {
        return _ok(_fbqStub, 'application/javascript', headers: headers);
      }
      if (path.contains('ad_status.js')) {
        return _ok(
          Uint8List.fromList(utf8.encode('window.google_ad_status=1;')),
          'application/javascript',
          headers: headers,
        );
      }
      if (host.contains('imasdk.googleapis.com') || path.contains('ima3.js')) {
        return _ok(
          Uint8List.fromList(utf8.encode('window.google=window.google||{};window.google.ima=window.google.ima||{AdsLoader:function(){},AdDisplayContainer:function(){},AdsRequest:function(){}};')),
          'application/javascript',
          headers: headers,
        );
      }
      if (host.contains('googlesyndication') ||
          host.contains('doubleclick') ||
          path.contains('adsbygoogle') ||
          path.contains('gpt.js')) {
        return _ok(_gptStub, 'application/javascript', headers: headers);
      }
      return _ok(_noopJs, 'application/javascript', headers: headers);
    }

    if (kind == 'image') {
      return _ok(_transparentGif1x1, 'image/gif', encoding: null, headers: headers);
    }

    if (kind == 'stylesheet') {
      return _ok(_noopCss, 'text/css', headers: headers);
    }

    // Evita ERR_FAILED (status 0) por CORS en fetch/XHR bloqueados (ej. YouTube USDAI /pagead/id y measurement).
    if (kind == 'xmlhttprequest' &&
        (path.contains('/pagead/') ||
            path.contains('/measurement/') ||
            path.contains('/youtubei/'))) {
      return _ok(
        Uint8List.fromList(utf8.encode('{}')),
        'application/json',
        headers: headers,
      );
    }

    return WebResourceResponse(
      data: Uint8List(0),
      contentType: 'text/plain',
      // En WebView2 (Windows) contentEncoding se escribe como cabecera HTTP Content-Encoding;
      // enviar 'utf-8' provoca ERR_CONTENT_DECODING_FAILED en respuestas bloqueadas.
      contentEncoding: Platform.isWindows ? null : 'utf-8',
      statusCode: 204,
      reasonPhrase: 'No Content',
      headers: headers,
    );
  }

  static Map<String, String> _corsHeaders(String? pageUrl) {
    final origin = Uri.tryParse(pageUrl ?? '');
    if (origin != null &&
        origin.hasScheme &&
        origin.host.isNotEmpty &&
        (origin.scheme == 'http' || origin.scheme == 'https')) {
      return {
        'Cache-Control': 'no-store',
        'Access-Control-Allow-Origin': origin.origin,
        'Access-Control-Allow-Credentials': 'true',
      };
    }
    return const {'Cache-Control': 'no-store', 'Access-Control-Allow-Origin': '*'};
  }

  static WebResourceResponse _ok(
    Uint8List bytes,
    String contentType, {
    String? encoding = 'utf-8',
    Map<String, String> headers = const {'Cache-Control': 'no-store'},
  }) {
    final isWindows = Platform.isWindows;
    final resolvedType =
        isWindows && encoding == 'utf-8' ? '$contentType; charset=utf-8' : contentType;
    return WebResourceResponse(
      data: bytes,
      contentType: resolvedType,
      contentEncoding: isWindows ? null : encoding,
      statusCode: 200,
      reasonPhrase: 'OK',
      headers: headers,
    );
  }
}
