// conversation_video_html_builder.dart — Constructor HTML/WebView real para video local y YouTube.
//
// QUÉ HACE:
// Construye la carga inicial (`InAppWebViewInitialData` o `URLRequest`) y las opciones de `InAppWebView`
// compartidas entre la ventana flotante PiP (`FloatingVideoController`) y `VideoPlayerSheet`.
//
// CÓMO FUNCIONA:
// - En YouTube usa `baseUrl: https://www.youtube-nocookie.com` con `referrerpolicy` válido para evitar
//   el bloqueo Error 153 y mantiene el `<iframe>` en un lienzo virtual >= 356×200 px escalado por CSS
//   cuando la ventana chiquita PiP mide menos de 200 px de alto (evitando la auto-pausa de YouTube).
// - En archivos locales construye un `<video>` HTML5 real a partir de `ConversationMediaSource`.
//
// POR QUÉ EXISTE:
// Aplica DRY y SRP eliminando código duplicado y manteniendo cada reproductor < 199 líneas.
library;

import 'dart:convert';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'conversation_media_source.dart';

/// Configuración lista para montar un reproductor `InAppWebView` sin pausas en miniatura.
final class ResolvedVideoWebPayload {
  const ResolvedVideoWebPayload({
    required this.settings,
    this.initialData,
    this.initialUrlRequest,
  });

  final InAppWebViewSettings settings;
  final InAppWebViewInitialData? initialData;
  final URLRequest? initialUrlRequest;
}

/// Fábrica de cargas HTML5/Embed reales para video en ventana chiquita y modal.
abstract final class ConversationVideoHtmlBuilder {
  static const HtmlEscape _html = HtmlEscape();

  /// Resuelve configuración, origen seguro y documento HTML para YouTube, URL remota o archivo local.
  static ResolvedVideoWebPayload build({
    required String urlOrPath,
    String? youTubeId,
    bool showNativeControls = true,
  }) {
    final cleanYt = youTubeId?.trim() ?? '';
    final isYouTube = cleanYt.isNotEmpty;
    final source = ConversationMediaSource(urlOrPath);
    final isLocalFile = !isYouTube && source.isLocal;

    final settings = InAppWebViewSettings(
      javaScriptEnabled: true,
      mediaPlaybackRequiresUserGesture: false,
      allowsInlineMediaPlayback: true,
      allowBackgroundAudioPlaying: true,
      allowsPictureInPictureMediaPlayback: true,
      useHybridComposition: true,
      hardwareAcceleration: true,
      allowFileAccess: isLocalFile,
      allowFileAccessFromFileURLs: isLocalFile,
      supportZoom: false,
      transparentBackground: false,
    );

    if (isYouTube) {
      final safeId = cleanYt.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
      final controlsParam = showNativeControls ? '1' : '1';
      return ResolvedVideoWebPayload(
        settings: settings,
        initialData: InAppWebViewInitialData(
          baseUrl: WebUri('https://www.youtube-nocookie.com'),
          data: '''
<!DOCTYPE html>
<html>
<head>
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>
  html,body{margin:0;padding:0;width:100%;height:100%;background:#000;overflow:hidden;}
  #stage{position:fixed;top:0;left:0;width:100%;height:100%;transform-origin:top left;}
  iframe{width:100%;height:100%;border:0;display:block;}
</style>
</head>
<body>
<div id="stage">
  <iframe id="yt" referrerpolicy="strict-origin-when-cross-origin"
    src="https://www.youtube-nocookie.com/embed/$safeId?autoplay=1&playsinline=1&controls=$controlsParam&rel=0&enablejsapi=1&origin=https://www.youtube-nocookie.com"
    allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture"
    allowfullscreen></iframe>
</div>
<script>
  (function(){
    try{
      Object.defineProperty(document,'hidden',{get:()=>false,configurable:true});
      Object.defineProperty(document,'visibilityState',{get:()=>'visible',configurable:true});
    }catch(_){}
    function fit(){
      const st=document.getElementById('stage');
      if(!st)return;
      const w=window.innerWidth||320, h=window.innerHeight||180;
      if(h<204||w<204){
        const vw=Math.max(360, Math.round(204*(w/Math.max(h,1))));
        const vh=204;
        st.style.width=vw+'px'; st.style.height=vh+'px';
        st.style.transform='scale('+(w/vw)+','+(h/vh)+')';
      }else{
        st.style.width='100%'; st.style.height='100%'; st.style.transform='none';
      }
    }
    window.addEventListener('resize',fit,{passive:true});
    fit();
    window.__nanoSetPlaying=function(play){
      const f=document.getElementById('yt');
      f?.contentWindow?.postMessage(JSON.stringify({event:'command',func:play?'playVideo':'pauseVideo',args:[]}),'*');
    };
  })();
</script>
</body>
</html>''',
        ),
      );
    }

    if (source.isRemote) {
      return ResolvedVideoWebPayload(
        settings: settings,
        initialUrlRequest: URLRequest(url: WebUri(source.value)),
      );
    }

    final safeSrc = _html.convert(source.playbackUrl);
    return ResolvedVideoWebPayload(
      settings: settings,
      initialData: InAppWebViewInitialData(
        baseUrl: WebUri('file:///'),
        data: '''
<!DOCTYPE html>
<html>
<head><meta name="viewport" content="width=device-width,initial-scale=1">
<style>html,body{margin:0;width:100%;height:100%;background:#000;display:flex;align-items:center;justify-content:center;overflow:hidden;}video{width:100%;height:100%;object-fit:contain;outline:none;}</style>
</head>
<body>
<video id="v" controls autoplay playsinline src="$safeSrc"></video>
<script>window.__nanoSetPlaying=function(p){const v=document.getElementById('v');if(v){p?v.play():v.pause();}};</script>
</body>
</html>''',
      ),
    );
  }
}
