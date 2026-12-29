// browser_adblock_youtube_pruner.part.dart — Poda rápida de anuncios y formatos pesados en JSON de YouTube.
//
// QUÉ HACE:
// Elimina claves publicitarias (`adPlacements`, `playerAds`, `adSlots`, `adBreakHeartbeatParams`) y
// recorta `streamingData.adaptiveFormats` en Modo Música dejando un vídeo mínimo (`144p`) y audio ligero.
//
// CÓMO FUNCIONA:
// - Ejecuta primero un filtro rápido de texto (`hasCandidateToken`) antes de invocar `JSON.parse` para
//   evitar doble parseo en respuestas limpias de `/next` o `/get_watch`.
// - Omite subárboles de UI pesados (`thumbnails`, `runs`, `accessibility`, `loggingDirectives`) durante la poda.
//
// POR QUÉ EXISTE:
// Reduce consumo de CPU/RAM en el hilo principal del WebView manteniendo `< 199` líneas por archivo (SRP).

part of 'browser_adblock_network_interceptor.dart';

const String _youtubePayloadPrunerScript = r'''
  const AD_KEYS = new Set([
    'adPlacements','playerAds','adSlots','adBreakHeartbeatParams',
    'adBreakParams','playerAdParams','adSlotRenderer','feedAdMetadataViewModel',
    'adClientParams','upsellDialogRenderer','youThereRenderer','bottomSheetOverlayRenderer',
    'bkaEnforcementMessageViewModel','enforcementMessageViewModel'
  ]);
  const SKIP_KEYS = new Set([
    'thumbnails','runs','accessibility','loggingDirectives',
    'serviceTrackingParams','commandMetadata','frameworkUpdates'
  ]);
  const nativeParse = JSON.parse;
  const isAppleMobile = /iP(hone|ad|od)/i.test(navigator.userAgent || '') ||
    (navigator.platform === 'MacIntel' && (navigator.maxTouchPoints || 0) > 1);
  const canWebmAudio = (() => {
    if (isAppleMobile) return false;
    try {
      const a = document.createElement('audio');
      return !!(a.canPlayType('audio/webm; codecs="opus"') || a.canPlayType('audio/webm'));
    } catch (_) { return true; }
  })();

  function prune(o, depth, seen, budget) {
    if (!o || typeof o !== 'object' || depth > 8 || seen.has(o) || ++budget.nodes > 4000) return false;
    seen.add(o);
    let hit = false;
    for (const k of Object.keys(o)) {
      if (AD_KEYS.has(k)) { delete o[k]; hit = true; }
      else if (!SKIP_KEYS.has(k) && prune(o[k], depth + 1, seen, budget)) hit = true;
    }
    return hit;
  }

  // En Modo Música poda pistas de vídeo pesadas (720p/1080p) antes del byte #1:
  // conserva solo el vídeo 144p más ligero (~50 kbps) y audio compatible (Opus en Android, MP4/AAC en iOS).
  function pruneStreamingEco(o) {
    if (!window.__nanoMusicAudioEco || !o || typeof o !== 'object') return false;
    const sd = o.streamingData;
    if (!sd || !Array.isArray(sd.adaptiveFormats) || sd.adaptiveFormats.length < 3) return false;
    const videos = [], audios = [], others = [];
    for (const f of sd.adaptiveFormats) {
      const m = String(f?.mimeType || '');
      if (m.startsWith('video/')) videos.push(f);
      else if (m.startsWith('audio/')) audios.push(f);
      else others.push(f);
    }
    if (!audios.length || videos.length <= 1) return false;
    videos.sort((a, b) => (a.averageBitrate || a.bitrate || 9e9) - (b.averageBitrate || b.bitrate || 9e9));
    let keptVideos = videos;
    let keptAudios = audios;
    if (!canWebmAudio) {
      const mp4Videos = videos.filter(v => String(v?.mimeType || '').startsWith('video/mp4'));
      if (mp4Videos.length) keptVideos = mp4Videos;
      const mp4Audios = audios.filter(a => String(a?.mimeType || '').startsWith('audio/mp4'));
      if (mp4Audios.length) keptAudios = mp4Audios;
    }
    if (window.__nanoMusicUltraSave) {
      const lite = keptAudios.filter(a => {
        const bps = a.averageBitrate || a.bitrate || 0;
        return bps >= 45000 && bps <= 95000;
      });
      if (lite.length) keptAudios = lite;
    }
    sd.adaptiveFormats = [keptVideos[0], ...keptAudios, ...others];
    return true;
  }

  function clean(o) {
    const adHit = window.__nanoAdsOn !== false && prune(o, 0, new WeakSet(), { nodes: 0 });
    const ecoHit = pruneStreamingEco(o);
    return adHit || ecoHit;
  }
  window.__nanoPruneYouTubeAds = clean;

  function notify() {
    try { window.flutter_inappwebview?.callHandler('nanoShieldBlocked', 1); } catch (_) {}
  }

  function hasCandidateToken(text) {
    if (typeof text !== 'string' || text.length < 16) return false;
    const hasAds = window.__nanoAdsOn !== false && (
      text.includes('adPlacements') || text.includes('playerAds') ||
      text.includes('adSlots') || text.includes('adBreakHeartbeatParams') ||
      text.includes('adBreakParams') || text.includes('adSlotRenderer') ||
      text.includes('feedAdMetadataViewModel') || text.includes('adClientParams') ||
      text.includes('youThereRenderer') || text.includes('EnforcementMessageViewModel')
    );
    const hasEco = !!window.__nanoMusicAudioEco && text.includes('adaptiveFormats');
    return hasAds || hasEco;
  }

  function pruneText(text) {
    if (!hasCandidateToken(text)) return text;
    try {
      const obj = nativeParse(text);
      if (!clean(obj)) return text;
      notify();
      return JSON.stringify(obj);
    } catch (_) { return text; }
  }
''';
