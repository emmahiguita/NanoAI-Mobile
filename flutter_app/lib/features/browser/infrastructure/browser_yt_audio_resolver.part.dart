// browser_yt_audio_resolver.part.dart — Resolución InnerTube multi-cliente con caché por expiración.
//
// QUÉ HACE:
// Resuelve la URL progresiva pura `audio/*` de un video de YouTube (`VISIONOS`, `IOS`,
// `ANDROID`) seleccionando AAC (`140`/`139`) en WebKit/iOS o Opus (`251`/`250`/`249`) en Android.
//
// CÓMO FUNCIONA:
// - Recuerda el índice del último cliente exitoso (`preferredClientIdx`) para gastar solo
//   1 petición HTTPS por pista en lugar de reintentar clientes bloqueados cada vez.
// - Valida `?expire=` de la URL firmada de GoogleVideo en `cache` para no servir enlaces
//   caducados al usar Anterior o reanudar sesiones largas.
//
// POR QUÉ EXISTE:
// Mantiene `browser_yt_audio_only_engine.dart` por debajo de 199 líneas separando red/códecs (SRP).

part of 'browser_yt_audio_only_engine.dart';

const String _ytAudioResolverScript = r'''
    const CLIENTS = [
      { clientName: 'VISIONOS', clientVersion: '1.02', osName: 'visionOS', osVersion: '2.0' },
      { clientName: 'IOS', clientVersion: '21.26.4', deviceModel: 'iPhone16,2', osName: 'iOS', osVersion: '18.3.0' },
      { clientName: 'ANDROID', clientVersion: '21.26.364', androidSdkVersion: 35, osName: 'Android', osVersion: '15' }
    ];
    const ITAGS_OPUS_FIRST = [251, 250, 140, 249, 139];
    const ITAGS_OPUS_ULTRA = [249, 250, 139, 251, 140];
    const ITAGS_AAC_ONLY = [140, 139];
    const ITAGS_AAC_ULTRA = [139, 140];
    const isAppleMobile = /iP(hone|ad|od)/i.test(navigator.userAgent || '') ||
      (navigator.platform === 'MacIntel' && (navigator.maxTouchPoints || 0) > 1);
    const isUltraSave = () => !!(window.__nanoMusicUltraSave || window.__nanoDataPolicyCfg?.ds);
    let preferredClientIdx = 0, supportsOpusCache = null;
    const cache = new Map();

    function supportsWebmOpus(v) {
      if (isAppleMobile) return false;
      if (supportsOpusCache !== null) return supportsOpusCache;
      try {
        supportsOpusCache = !!(v && (v.canPlayType('audio/webm; codecs="opus"') || v.canPlayType('audio/webm')));
      } catch (_) { supportsOpusCache = true; }
      return supportsOpusCache;
    }

    function computeExpiresAt(rawUrl) {
      const fallback = Date.now() + 3 * 3600 * 1000;
      try {
        const exp = Number(new URL(rawUrl).searchParams.get('expire') || 0);
        return exp > 0 ? Math.min(exp * 1000 - 120000, fallback) : fallback;
      } catch (_) { return fallback; }
    }

    function pickAudioUrl(data, allowOpus) {
      if (!data || data.videoDetails?.isLive || data.videoDetails?.isLiveContent) return null;
      const formats = data.streamingData?.adaptiveFormats;
      if (!Array.isArray(formats)) return null;
      const audio = formats.filter(f =>
        f && typeof f.url === 'string' && f.url.startsWith('http') &&
        typeof f.mimeType === 'string' &&
        (allowOpus ? f.mimeType.startsWith('audio/') : f.mimeType.startsWith('audio/mp4')) &&
        f.contentLength
      );
      if (!audio.length) return null;
      const ultra = isUltraSave();
      const order = allowOpus
        ? (ultra ? ITAGS_OPUS_ULTRA : ITAGS_OPUS_FIRST)
        : (ultra ? ITAGS_AAC_ULTRA : ITAGS_AAC_ONLY);
      for (const itag of order) {
        const hit = audio.find(f => Number(f.itag) === itag);
        if (hit) return hit.url;
      }
      audio.sort((a, b) => (a.bitrate || 0) - (b.bitrate || 0));
      return audio[ultra ? 0 : Math.min(1, audio.length - 1)].url;
    }

    async function resolveDirectAudio(vid, allowOpus) {
      const cacheKey = vid + (allowOpus ? ':opus' : ':aac') + (isUltraSave() ? ':ultra' : ':std');
      const cached = cache.get(cacheKey);
      if (cached) {
        if (Date.now() < cached.expiresAt) return cached.url;
        cache.delete(cacheKey);
      }
      const apiKey = window.ytcfg?.get?.('INNERTUBE_API_KEY') || '';
      const endpoint = apiKey
        ? '/youtubei/v1/player?key=' + encodeURIComponent(apiKey)
        : '/youtubei/v1/player?prettyPrint=false';
      const visitor = window.ytcfg?.get?.('VISITOR_DATA') || '';
      for (let step = 0; step < CLIENTS.length; step++) {
        const idx = (preferredClientIdx + step) % CLIENTS.length;
        try {
          const headers = { 'Content-Type': 'application/json' };
          if (visitor) headers['X-Goog-Visitor-Id'] = visitor;
          const res = await fetch(endpoint, {
            method: 'POST',
            headers,
            credentials: isAppleMobile ? 'same-origin' : 'omit',
            body: JSON.stringify({
              videoId: vid,
              context: { client: Object.assign({ hl: 'es', gl: 'US' }, CLIENTS[idx]) },
              contentCheckOk: true,
              racyCheckOk: true
            })
          });
          if (!res.ok) continue;
          const url = pickAudioUrl(await res.json(), allowOpus);
          if (url) {
            preferredClientIdx = idx;
            if (cache.size > 24) cache.delete(cache.keys().next().value);
            cache.set(cacheKey, { url, expiresAt: computeExpiresAt(url) });
            return url;
          }
        } catch (_) {}
      }
      return null;
    }
''';
