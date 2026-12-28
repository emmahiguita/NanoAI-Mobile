// browser_adblock_network_interceptor.dart — Interceptor JS de anuncios y eco multimedia en YouTube.
//
// QUÉ HACE:
// Intercepta `fetch` y `XMLHttpRequest` en YouTube para bloquear pings publicitarios y delegar en
// `browser_adblock_youtube_pruner.part.dart` la poda de anuncios y formatos pesados en Modo Música.
//
// POR QUÉ EXISTE:
// Filtra respuestas JSON antes de entregarlas al reproductor reduciendo tráfico y CPU (< 199 líneas).
library;

part 'browser_adblock_youtube_pruner.part.dart';

/// Complementa el bloqueo nativo de YouTube con un filtro de datos publicitarios.
abstract final class BrowserAdblockNetworkInterceptor {
  /// Conserva el getter previo para llamadores que solo activan escudos completos.
  static String get script => buildScript();

  /// Instala el filtro antes de cargar los scripts propios del reproductor.
  static String buildScript({
    bool blockAds = true,
    bool musicAudioEco = false,
    bool dataSaver = false,
  }) =>
      'window.__nanoAdsOn = ${blockAds ? 'true' : 'false'};\n'
      'window.__nanoMusicAudioEco = ${musicAudioEco ? 'true' : 'false'};\n'
      'window.__nanoMusicUltraSave = ${dataSaver ? 'true' : 'false'};\n'
      '$_interceptorHead\n$_youtubePayloadPrunerScript\n$_interceptorTail';

  static const String _interceptorHead = r'''
(function() {
  const youtube = h => /(^|\.)youtube(-nocookie)?\.com$/.test(h);
  const h = location.hostname;
  if (!youtube(h) || window.__nanoNetInterceptorInstalled) return;
  window.__nanoNetInterceptorInstalled = true;
  window.google_ad_status = 1;
  const AD_PATH = /\/api\/stats\/ads|\/youtubei\/v1\/player\/ad_break|\/_get_ads|\/pagead\/|\/get_midroll_info|\/ad_query|\/ytcs\/adinteraction|\/ptracking|\/get_video_info.*ad_flags|adsense_ad|\/api\/stats\/delayplay\?.*ad/;
  const AD_HOSTS = ['googlesyndication.com','doubleclick.net','googleadservices.com','ads.youtube.com'];
  const PLAYER_PATH = /\/youtubei\/v1\/(player|next|get_watch|browse|search|navigation\/resolve_url|reel\/reel_item_watch|reel\/reel_watch_sequence)(\/|$)/;

  function urlOf(raw) {
    try { return new URL(typeof raw === 'string' ? raw : raw.url || String(raw), location.href); }
    catch (_) { return null; }
  }
  function isAd(u) {
    return window.__nanoAdsOn !== false && u &&
      (AD_HOSTS.some(d => u.hostname === d || u.hostname.endsWith('.' + d)) ||
      (youtube(u.hostname) && AD_PATH.test(u.pathname + u.search)));
  }
  const isPlayer = u => u && youtube(u.hostname) && PLAYER_PATH.test(u.pathname);
''';

  static const String _interceptorTail = r'''
  const nativeFetch = window.fetch;
  if (nativeFetch) {
    window.fetch = function(input) {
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
        if (!res.ok || res.type === 'opaque') return res;
        try {
          const text = await res.clone().text();
          const cleanedText = pruneText(text);
          if (cleanedText === text) return res;
          const headers = new Headers(res.headers);
          headers.delete('content-length');
          headers.delete('content-encoding');
          const result = new Response(cleanedText, {
            status: res.status, statusText: res.statusText, headers
          });
          for (const key of ['url','redirected','type']) {
            try { Object.defineProperty(result, key, { value: res[key] }); } catch (_) {}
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
    this.__nanoCycle = (this.__nanoCycle || 0) + 1;
    this.__nanoAd = isAd(u);
    if (this.__nanoSynthetic) {
      for (const key of ['readyState', 'status', 'responseText', 'response']) delete this[key];
      this.__nanoSynthetic = false;
    }
    this.__nanoPlayer = isPlayer(u);
    this.__nanoCleanText = null;
    return nativeOpen.apply(this, arguments);
  };
  XP.send = function() {
    if (this.__nanoAd) {
      notify();
      this.__nanoSynthetic = true;
      try {
        Object.defineProperty(this, 'readyState', { value: 4, configurable: true });
        Object.defineProperty(this, 'status', { value: 200, configurable: true });
        Object.defineProperty(this, 'responseText', { value: '{}', configurable: true });
        Object.defineProperty(this, 'response', {
          value: this.responseType === 'json' ? {} : '{}', configurable: true
        });
      } catch (_) {}
      const generation = this.__nanoCycle;
      setTimeout(() => {
        if (generation !== this.__nanoCycle) return;
        for (const ev of ['readystatechange', 'load', 'loadend']) {
          try { this.dispatchEvent(new Event(ev)); } catch (_) {}
        }
      }, 0);
      return;
    }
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
            try { clean(obj); } catch (_) {}
            return obj;
          }
          return !this.responseType || this.responseType === 'text'
            ? cleaned(this) : rr.get.call(this);
        }
      });
    } catch (_) {}
  }
  // Blindaje anti-bypass uBO/AdGuard: evita iframes about:blank sin hooks y onAbnormalityDetected.
  try {
    const origAppend = Node.prototype.appendChild;
    Node.prototype.appendChild = function(node) {
      const res = origAppend.apply(this, arguments);
      try {
        if (node && node.tagName === 'IFRAME' && (!node.src || node.src === 'about:blank') && node.contentWindow) {
          node.contentWindow.fetch = window.fetch;
          node.contentWindow.Request = window.Request;
        }
      } catch (_) {}
      return res;
    };
    const origThen = Promise.prototype.then;
    Promise.prototype.then = function(onFulfilled, onRejected) {
      if (typeof onFulfilled === 'function' && String(onFulfilled).includes('onAbnormalityDetected')) {
        return origThen.call(this, () => {}, onRejected);
      }
      return origThen.apply(this, arguments);
    };
  } catch (_) {}
})();
''';
}
