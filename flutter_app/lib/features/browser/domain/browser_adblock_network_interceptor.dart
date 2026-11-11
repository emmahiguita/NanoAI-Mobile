/// Complementa el bloqueo nativo en YouTube: elimina datos publicitarios del
/// reproductor. No puede eliminar anuncios insertados en el propio vídeo.
abstract final class BrowserAdblockNetworkInterceptor {
  /// Se instala en el mundo de la página antes de sus scripts, sin repetir red.
  static const String script = r'''
(function() {
  const youtube = h => /(^|\.)youtube(-nocookie)?\.com$/.test(h);
  if (!youtube(location.hostname) || window.__nanoNetInterceptorInstalled) return;
  window.__nanoNetInterceptorInstalled = true;
  const AD_PATH = /\/api\/stats\/ads|\/pagead\/|\/get_midroll_info|\/ad_query|\/ytcs\/adinteraction|\/ptracking/;
  const AD_HOSTS = ['googlesyndication.com','doubleclick.net','googleadservices.com'];
  const PLAYER_PATH = /\/youtubei\/v1\/(player|next|reel\/reel_item_watch|browse)(\/|$)/;
  const AD_KEYS = new Set([
    'adPlacements','playerAds','adSlots','adBreakHeartbeatParams',
    'adPlacementRenderer','inFeedAdLayoutRenderer','promotedVideoRenderer',
    'promotedSparklesWebRenderer','compactPromotedVideoRenderer'
  ]);
  function urlOf(raw) {
    try { return new URL(typeof raw === 'string' ? raw : raw.url || String(raw), location.href); }
    catch (_) { return null; }
  }
  function isAd(u) {
    return u && (AD_HOSTS.some(h => u.hostname === h || u.hostname.endsWith('.' + h)) ||
      (youtube(u.hostname) && AD_PATH.test(u.pathname)));
  }
  const isPlayer = u => u && youtube(u.hostname) && PLAYER_PATH.test(u.pathname);
  const nativeParse = JSON.parse;
  const nativeJson = Response.prototype.json;
  // Revivers y configuraciones globales pueden tener ciclos; se acota el trabajo.
  function prune(o, depth, seen, budget) {
    if (!o || typeof o !== 'object' || depth > 32 ||
        seen.has(o) || ++budget.nodes > 10000) return false;
    seen.add(o);
    let hit = false;
    for (const k of Object.keys(o)) {
      if (AD_KEYS.has(k)) { delete o[k]; hit = true; }
      else if (prune(o[k], depth + 1, seen, budget)) hit = true;
    }
    return hit;
  }
  function clean(o) { return prune(o, 0, new WeakSet(), { nodes: 0 }); }
  window.__nanoPruneYouTubeAds = clean;
  function notify() {
    try { window.flutter_inappwebview?.callHandler('nanoShieldBlocked', 1); } catch (_) {}
  }
  function pruneText(text) {
    try {
      const obj = nativeParse(text);
      if (!clean(obj)) return text;
      notify();
      return JSON.stringify(obj);
    } catch (_) { return text; }
  }
  // YouTube también obtiene datos desde JSON.parse y Response.json, sin pasar
  // por los wrappers fetch/XHR. Se limpia antes de entregar el objeto al player.
  JSON.parse = function() {
    const obj = nativeParse.apply(this, arguments);
    try { if (clean(obj)) notify(); } catch (_) {}
    return obj;
  };
  Response.prototype.json = function() {
    return nativeJson.apply(this, arguments).then(obj => {
      try { if (clean(obj)) notify(); } catch (_) {}
      return obj;
    });
  };
  const nativeFetch = window.fetch;
  if (nativeFetch) {
    window.fetch = function(input, init) {
      const u = urlOf(input);
      if (isAd(u)) {
        notify();
        return Promise.resolve(new Response('{}', {
          status: 200, headers: { 'Content-Type': 'application/json' }
        }));
      }
      const pending = nativeFetch.apply(this, arguments);
      if (!isPlayer(u)) return pending;
      return pending.then(async res => {
        // La copia protege el cuerpo original y sus metadatos ante cualquier fallo.
        if (!res.ok || res.type === 'opaque') return res;
        try {
          const text = await res.clone().text();
          const clean = pruneText(text);
          if (clean === text) return res;
          const headers = new Headers(res.headers);
          headers.delete('content-length');
          headers.delete('content-encoding');
          const result = new Response(clean, {
            status: res.status, statusText: res.statusText, headers
          });
          for (const key of ['url','redirected','type']) {
            Object.defineProperty(result, key, { value: res[key] });
          }
          return result;
        } catch (_) { return res; }
      });
    };
  }
  const XP = XMLHttpRequest.prototype;
  const nativeOpen = XP.open, nativeSend = XP.send;
  const rt = Object.getOwnPropertyDescriptor(XP, 'responseText');
  const rr = Object.getOwnPropertyDescriptor(XP, 'response');
  XP.open = function(method, url) {
    const u = urlOf(url);
    this.__nanoAd = isAd(u);
    this.__nanoPlayer = isPlayer(u);
    this.__nanoCleanText = null;
    // Una respuesta local usa el ciclo XHR nativo, incluidos abort y reutilización.
    // Si CSP rechaza data:, se emite el error nativo sin descargar el anuncio.
    if (this.__nanoAd) {
      return nativeOpen.call(this, 'GET', 'data:application/json,%7B%7D',
        arguments.length > 2 ? arguments[2] : true);
    }
    return nativeOpen.apply(this, arguments);
  };
  XP.send = function() {
    if (this.__nanoAd) notify();
    return nativeSend.apply(this, arguments);
  };
  function cleaned(xhr) {
    if (xhr.__nanoCleanText === null) xhr.__nanoCleanText = pruneText(rt.get.call(xhr));
    return xhr.__nanoCleanText;
  }
  if (rt && rr) {
    try {
      Object.defineProperty(XP, 'responseText', {
        configurable: true, enumerable: rt.enumerable,
        get() {
          const textType = !this.responseType || this.responseType === 'text';
          return this.__nanoPlayer && this.readyState === 4 && textType
            ? cleaned(this) : rt.get.call(this);
        }
      });
      Object.defineProperty(XP, 'response', {
        configurable: true, enumerable: rr.enumerable,
        get() {
          if (!this.__nanoPlayer || this.readyState !== 4) return rr.get.call(this);
          if (this.responseType === 'json') {
            const obj = rr.get.call(this);
            try { if (clean(obj)) notify(); } catch (_) {}
            return obj;
          }
          return !this.responseType || this.responseType === 'text'
            ? cleaned(this) : rr.get.call(this);
        }
      });
    } catch (_) { /* Un prototipo protegido conserva las respuestas nativas. */ }
  }
})();
''';
}
