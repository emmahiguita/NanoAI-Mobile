// QUÉ: Script de interceptación de red que bloquea manifests de anuncios de YouTube
//      antes de que se descarguen, usando fetch y XMLHttpRequest wrapping.
// CÓMO: Sobreescribe window.fetch y XMLHttpRequest.prototype.open/send en AT_DOCUMENT_START.
//       Patrón ampliado con get_midroll_info, ad_query y adsense_ad para YouTube mid-roll.
// POR QUÉ: Al cortar el manifest del anuncio en la red, YouTube no tiene datos para
//           iniciar la reproducción del ad, eliminando el anuncio antes del skip (< 85 líneas).

abstract final class BrowserAdblockNetworkInterceptor {
  /// Script que corta las peticiones de red de anuncios de YouTube en fetch y XHR.
  /// Debe inyectarse con UserScriptInjectionTime.AT_DOCUMENT_START para actuar
  /// antes de que el player de YouTube inicialice su capa de anuncios.
  static const String script = r'''
(function() {
  if (window.__nanoNetInterceptorInstalled) return;
  window.__nanoNetInterceptorInstalled = true;

  // Patrones de URL que corresponden a manifests, beacons o stats de anuncios de YouTube.
  // No bloquear /api/stats/playback ni /api/stats/watchtime (necesarios para reproducción).
  const AD_PATTERNS = [
    /\/api\/stats\/ads/,
    /\/pagead\//,
    /\/get_video_info.*ad_flags/,
    /\/get_midroll_info/,
    /\/ad_query\?/,
    /adsense_ad/,
    /googlesyndication\.com/,
    /doubleclick\.net/,
    /googleadservices\.com/,
    /\/ptracking\?/,
    /\/api\/stats\/delayplay\?.*ad/
  ];

  function isAdUrl(raw) {
    if (!raw) return false;
    const s = typeof raw === 'string' ? raw : (raw.url || raw.href || String(raw));
    return AD_PATTERNS.some(r => r.test(s));
  }

  // Intercepta fetch: devuelve respuesta vacía para URLs de anuncio.
  const _origFetch = window.fetch;
  if (_origFetch) {
    window.fetch = function(input, init) {
      if (isAdUrl(input)) {
        return Promise.resolve(new Response('{}', {
          status: 200,
          headers: { 'Content-Type': 'application/json' }
        }));
      }
      return _origFetch.apply(this, arguments);
    };
  }

  // Intercepta XHR: cancela peticiones de anuncio antes del send().
  const _origOpen = XMLHttpRequest.prototype.open;
  const _origSend = XMLHttpRequest.prototype.send;

  XMLHttpRequest.prototype.open = function(method, url, async, user, pass) {
    this._nanoBlocked = isAdUrl(url);
    if (this._nanoBlocked) {
      // Redirige a about:blank para que open() no falle pero send() se aborte.
      return _origOpen.call(this, method, 'about:blank',
        async !== false, user, pass);
    }
    return _origOpen.apply(this, arguments);
  };

  XMLHttpRequest.prototype.send = function(body) {
    if (this._nanoBlocked) {
      // Simula respuesta vacía inmediata sin llegar al servidor.
      Object.defineProperty(this, 'readyState', { get: () => 4 });
      Object.defineProperty(this, 'status', { get: () => 200 });
      Object.defineProperty(this, 'responseText', { get: () => '{}' });
      return;
    }
    return _origSend.apply(this, arguments);
  };
})();
''';
}
