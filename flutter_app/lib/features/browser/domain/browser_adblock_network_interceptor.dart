// QUÉ: Interceptor de red de YouTube: corta peticiones de anuncios y LIMPIA los
//      datos de anuncios de las respuestas del reproductor (/youtubei/v1/player|next|reel).
// CÓMO: Envuelve window.fetch y XMLHttpRequest en AT_DOCUMENT_START.
//       - URLs de anuncio → respuesta vacía sintética (fetch) o XHR que dispara
//         readystatechange/load/loadend para que la página no quede esperando.
//       - Respuestas JSON del reproductor → se eliminan adPlacements/playerAds/adSlots
//         antes de que el player las lea (técnica json-prune de uBlock Origin).
// POR QUÉ: En la navegación SPA de m.youtube.com los anuncios llegan dentro de esas
//          respuestas, no en ytInitialPlayerResponse; sin limpiarlas el ad se reproduce.
//          Se autolimita a hosts de YouTube, así puede inyectarse en todas las cargas.

abstract final class BrowserAdblockNetworkInterceptor {
  /// Script inyectado con UserScriptInjectionTime.AT_DOCUMENT_START.
  static const String script = r'''
(function() {
  if (!/(^|\.)youtube(-nocookie)?\.com$/.test(location.hostname)) return;
  if (window.__nanoNetInterceptorInstalled) return;
  window.__nanoNetInterceptorInstalled = true;

  // Endpoints de anuncios/beacons y telemetría de interacción publicitaria (ytcs).
  const AD_PATTERNS = [
    /\/api\/stats\/ads/, /\/pagead\//, /\/get_video_info.*ad_flags/,
    /\/get_midroll_info/, /\/ad_query\?/, /adsense_ad/,
    /\/ytcs\/adinteraction/,
    /googlesyndication\.com/, /doubleclick\.net/, /googleadservices\.com/,
    /\/ptracking\?/, /\/api\/stats\/delayplay\?.*ad/
  ];
  // Respuestas del reproductor que pueden traer anuncios embebidos o listas de reproducción.
  const PLAYER_RE = /\/youtubei\/v1\/(player|next|reel\/reel_item_watch|browse)/;
  const AD_KEYS = [
    'adPlacements', 'playerAds', 'adSlots', 'adBreakHeartbeatParams',
    'adPlacementRenderer', 'inFeedAdLayoutRenderer', 'promotedVideoRenderer',
    'promotedSparklesWebRenderer', 'compactPromotedVideoRenderer'
  ];

  function urlOf(raw) {
    if (!raw) return '';
    return typeof raw === 'string' ? raw : (raw.url || raw.href || String(raw));
  }
  const isAdUrl = raw => { const s = urlOf(raw); return AD_PATTERNS.some(r => r.test(s)); };

  // Elimina claves de anuncio en profundidad limitada (las respuestas anidan playerResponse).
  function prune(o, depth) {
    if (!o || typeof o !== 'object' || depth > 6) return false;
    let hit = false;
    for (const k of AD_KEYS) if (k in o) { delete o[k]; hit = true; }
    for (const k in o) {
      const v = o[k];
      if (v && typeof v === 'object' && prune(v, depth + 1)) hit = true;
    }
    return hit;
  }
  function pruneText(text) {
    try {
      const obj = JSON.parse(text);
      return prune(obj, 0) ? JSON.stringify(obj) : text;
    } catch (_) { return text; }
  }
  function notify() {
    try { window.flutter_inappwebview?.callHandler('nanoShieldBlocked', 1); } catch (_) {}
  }

  // fetch: bloquea anuncios y reescribe respuestas del reproductor sin tocar streams.
  const _fetch = window.fetch;
  if (_fetch) {
    window.fetch = function(input, init) {
      const u = urlOf(input);
      if (isAdUrl(u)) {
        return Promise.resolve(new Response('{}', {
          status: 200, headers: { 'Content-Type': 'application/json' }
        }));
      }
      if (!PLAYER_RE.test(u)) return _fetch.apply(this, arguments);
      return _fetch.apply(this, arguments).then(res => {
        return res.text().then(text => {
          const out = pruneText(text);
          if (out === text) return new Response(text, { status: res.status, headers: res.headers });
          notify();
          return new Response(out, { status: res.status, headers: res.headers });
        });
      }).catch(err => {
        return _fetch.apply(this, arguments);
      });
    };
  }

  // XHR: bloqueo con eventos reales + limpieza de responseText/response.
  const XP = XMLHttpRequest.prototype;
  const _open = XP.open, _send = XP.send;
  const rtDesc = Object.getOwnPropertyDescriptor(XP, 'responseText');
  const rDesc = Object.getOwnPropertyDescriptor(XP, 'response');

  XP.open = function(method, url) {
    this.__nanoUrl = urlOf(url);
    this.__nanoBlocked = isAdUrl(url);
    return _open.apply(this, arguments);
  };

  XP.send = function(body) {
    if (this.__nanoBlocked) {
      const xhr = this;
      Object.defineProperty(xhr, 'readyState', { get: () => 4 });
      Object.defineProperty(xhr, 'status', { get: () => 200 });
      Object.defineProperty(xhr, 'responseText', { get: () => '{}' });
      Object.defineProperty(xhr, 'response', { get: () => '{}' });
      // Dispara los eventos para que los callbacks de la página no queden colgados.
      setTimeout(() => {
        ['readystatechange', 'load', 'loadend'].forEach(t => {
          try { xhr.dispatchEvent(new Event(t)); } catch (_) {}
        });
      }, 0);
      return;
    }
    if (PLAYER_RE.test(this.__nanoUrl || '') && rtDesc && rDesc) {
      let cache = null;
      const cleaned = xhr => {
        if (cache === null) cache = pruneText(rtDesc.get.call(xhr));
        return cache;
      };
      Object.defineProperty(this, 'responseText', {
        get() { return this.readyState === 4 ? cleaned(this) : rtDesc.get.call(this); }
      });
      Object.defineProperty(this, 'response', {
        get() {
          const t = this.responseType;
          if (this.readyState !== 4 || (t && t !== 'text' && t !== 'json'))
            return rDesc.get.call(this);
          if (t === 'json') {
            // Con responseType 'json' responseText lanza: se poda el objeto nativo.
            const o = rDesc.get.call(this);
            try { prune(o, 0); } catch (_) {}
            return o;
          }
          return cleaned(this);
        }
      });
    }
    return _send.apply(this, arguments);
  };
})();
''';
}
