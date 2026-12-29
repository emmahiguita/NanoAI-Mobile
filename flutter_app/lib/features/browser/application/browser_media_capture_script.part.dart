// browser_media_capture_script.part.dart — Script DOM + InnerTube vivo para descargar música y vídeo.
//
// QUÉ HACE:
// Extrae audio/música directa (`audio/mp4`, `audio/mpeg`, `audio/webm`) y vídeo MP4 tanto de
// YouTube (`/watch` y `/shorts` vía `ytInitialPlayerResponse` + InnerTube `VISIONOS`/`IOS` con
// cookies del WebView) como de cualquier sitio web (`<audio>`, `<video>`, enlaces `.mp3`/`.m4a`/`.mp4`).
//
// CÓMO FUNCIONA:
// Se ejecuta vía `callAsyncJavaScript` desde `BrowserMediaCapture.scan` devolviendo candidatos
// con `url`, `kind`, `label`, `filename` y `mimeType` reales sin recargar la página.
//
// POR QUÉ EXISTE:
// Garantiza que `Música` y `Video` siempre aparezcan descargables al abrir la hoja (< 199 líneas).

part of 'browser_media_capture.dart';

const String _browserMediaScanScript = r'''
  const out = [];
  const seen = new Set();
  const safeName = (raw, ext) => {
    const clean = String(raw || 'nano_media')
      .replace(/\s*-\s*YouTube.*$/i, '')
      .replace(/[^\p{L}\p{N}\-_ ]+/gu, '')
      .trim().replace(/\s+/g, '_').slice(0, 52) || 'nano_media';
    return clean + '.' + ext;
  };
  const absolute = (v) => {
    if (!v) return '';
    try { return new URL(v, location.href).href; } catch (_) { return ''; }
  };
  const push = (url, kind, label, filename, mimeType) => {
    const resolved = absolute(url);
    if (!resolved || !/^(https?|blob|data):/i.test(resolved)) return;
    if (/^data:/i.test(resolved) && kind !== 'image') return;
    if (/\.(m3u8|mpd)(\?|#|$)/i.test(resolved)) return;
    const key = kind + '|' + resolved;
    if (seen.has(key)) return;
    seen.add(key);
    out.push({
      url: resolved, kind,
      label: String(label || '').replace(/\s+/g, ' ').trim().slice(0, 120),
      filename: filename || '', mimeType: mimeType || ''
    });
  };

  // 1. Extracción directa de Audio/Música + Video MP4 en YouTube usando la sesión viva del WebView.
  const host = (location.hostname || '').toLowerCase();
  if (host === 'youtube.com' || host.endsWith('.youtube.com')) {
    const p = document.querySelector('#movie_player, .html5-video-player');
    const vd = p?.getVideoData?.() || {};
    const vid = new URLSearchParams(location.search).get('v')
      || (location.pathname.match(/\/(?:shorts|live)\/([a-zA-Z0-9_-]{11})/) || [])[1]
      || vd.video_id || '';
    const title = vd.title || document.querySelector('.slim-video-information-title, ytd-watch-metadata h1')?.textContent?.trim() || document.title || 'YouTube';
    const addYtStreams = (sd) => {
      if (!sd) return false;
      const adaptive = Array.isArray(sd.adaptiveFormats) ? sd.adaptiveFormats : [];
      const muxed = Array.isArray(sd.formats) ? sd.formats : [];
      const audios = adaptive.filter(f => typeof f?.url === 'string' && f.url.startsWith('http') && String(f.mimeType || '').startsWith('audio/'))
        .sort((a, b) => (b.bitrate || 0) - (a.bitrate || 0));
      const isAppleMobile = /iP(hone|ad|od)/i.test(navigator.userAgent || '') ||
        (navigator.platform === 'MacIntel' && (navigator.maxTouchPoints || 0) > 1);
      const m4a = audios.filter(f => String(f.mimeType || '').startsWith('audio/mp4')).slice(0, 2);
      const webm = isAppleMobile ? [] : audios.filter(f => String(f.mimeType || '').startsWith('audio/webm')).slice(0, 1);
      const picked = m4a.length ? [...m4a, ...webm] : (isAppleMobile ? [] : audios.slice(0, 2));
      for (const a of picked) {
        const kbps = Math.max(48, Math.round((a.bitrate || 128000) / 1000));
        const isMp4 = String(a.mimeType || '').startsWith('audio/mp4');
        const ext = isMp4 ? 'm4a' : 'webm';
        push(a.url, 'audio', `${title} · Música ${kbps} kbps (${ext.toUpperCase()})`, safeName(title + '_' + kbps + 'k', ext), isMp4 ? 'audio/mp4' : 'audio/webm');
      }
      for (const v of muxed.filter(f => typeof f?.url === 'string' && f.url.startsWith('http')).slice(0, 3)) {
        const q = v.qualityLabel || 'MP4';
        push(v.url, 'video', `${title} · Video ${q} (MP4 + Audio)`, safeName(title + '_' + q, 'mp4'), 'video/mp4');
      }
      return out.some(x => x.kind === 'audio' || x.kind === 'video');
    };
    let gotYt = false;
    try {
      const pr = window.ytInitialPlayerResponse;
      if (pr?.videoDetails?.videoId === vid) gotYt = addYtStreams(pr.streamingData);
    } catch (_) {}
    if (!gotYt && vid) {
      const vdTok = (() => { try { return window.ytcfg?.get?.('VISITOR_DATA') || ''; } catch (_) { return ''; } })();
      const clients = [
        { clientName: 'VISIONOS', clientVersion: '1.04', clientScreen: 'WATCH', platform: 'MOBILE', deviceMake: 'Apple', deviceModel: 'RealityDevice17,1', osName: 'visionOS', osVersion: '26.6.0.23O770', hl: 'es', gl: 'US', ...(vdTok ? { visitorData: vdTok } : {}) },
        { clientName: 'VISIONOS', clientVersion: '0.1', platform: 'MOBILE', deviceMake: 'Apple', deviceModel: 'RealityDevice14,1', osName: 'VISION_OS', osVersion: '1.3', hl: 'es', gl: 'US', ...(vdTok ? { visitorData: vdTok } : {}) },
        { clientName: 'IOS_PRODUCER', clientVersion: '0.10', deviceMake: 'Apple', deviceModel: 'iPhone16,2', osName: 'iPhone', osVersion: '18.6.2.22G100', hl: 'es', gl: 'US' }
      ];
      for (const cl of clients) {
        try {
          const r = await fetch('/youtubei/v1/player?prettyPrint=false', {
            method: 'POST', credentials: 'same-origin',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ videoId: vid, context: { client: cl }, contentCheckOk: true, racyCheckOk: true })
          });
          if (!r.ok) continue;
          const j = await r.json();
          if (addYtStreams(j?.streamingData)) { gotYt = true; break; }
        } catch (_) {}
      }
    }
  }

  // 2. Escaneo universal DOM: <audio>, <video>, OpenGraph, JSON-LD, enlaces .mp3/.m4a/.mp4 y fotos.
  document.querySelectorAll('audio,video').forEach((m) => {
    const kind = m.tagName === 'AUDIO' ? 'audio' : 'video';
    const src = m.currentSrc || m.src || '';
    if (src && !(out.some(x => x.kind === 'audio' || x.kind === 'video') && src.startsWith('blob:'))) {
      push(src, kind, m.getAttribute('title') || m.getAttribute('aria-label') || document.title || '');
    }
  });
  document.querySelectorAll('audio source,video source').forEach((s) => {
    const kind = s.parentElement?.tagName === 'AUDIO' ? 'audio' : 'video';
    push(s.src || s.getAttribute('src') || '', kind, document.title || '');
  });
  [
    ['meta[property="og:audio"]', 'audio'], ['meta[property="og:audio:url"]', 'audio'],
    ['meta[property="og:video"]', 'video'], ['meta[property="og:video:secure_url"]', 'video'],
    ['meta[property="og:image"]', 'image'], ['meta[name="twitter:image"]', 'image']
  ].forEach(([sel, kind]) => {
    const n = document.querySelector(sel);
    if (n) push(n.getAttribute('content') || '', kind, document.title || '');
  });
  document.querySelectorAll('a[href]').forEach((a) => {
    const href = a.getAttribute('href') || '';
    const isAudio = /\.(mp3|m4a|ogg|opus|wav|aac|flac)(\?|#|$)/i.test(href);
    const isVideo = /\.(mp4|webm|m4v)(\?|#|$)/i.test(href);
    const isImage = /\.(jpg|jpeg|png|webp|gif)(\?|#|$)/i.test(href);
    if (isAudio || isVideo || isImage) {
      push(href, isAudio ? 'audio' : (isVideo ? 'video' : 'image'), a.textContent || a.getAttribute('title') || '');
    }
  });
  document.querySelectorAll('img').forEach((img) => {
    if (Math.max(img.naturalWidth || 0, img.width || 0) >= 240) {
      push(img.currentSrc || img.src || '', 'image', img.alt || '');
    }
  });
  return JSON.stringify(out.slice(0, 24));
''';
