import 'browser_youtube_ad_audio_guard.dart';

/// Controla anuncios YouTube con guardia de audio, salto del medio publicitario
/// y restauración del contenido; el bloqueo de red se mantiene en su propia capa.
abstract final class BrowserAdblockYtSkipper {
  /// Se instala antes del reproductor y se suspende con el documento, sin
  /// confundir controles ocultos con anuncios ni modificar el volumen del sistema.
  static String buildScript({
    bool dataSaver = false,
    bool rewritePlayerData = true,
  }) =>
      '''
(function() {
  const host = location.hostname;
  if (!(host === 'youtube.com' || host.endsWith('.youtube.com') ||
        host === 'youtube-nocookie.com' || host.endsWith('.youtube-nocookie.com'))) return;
  if (window.__nanoYtSkipperVersion === 6) return;
  window.__nanoYtSkipperInstalled = true;
  window.__nanoYtSkipperVersion = 6;
  // El contenedor móvil puede preceder en el DOM al reproductor real.
  function player() {
    return document.getElementById('movie_player') ||
      document.querySelector('.html5-video-player') || document.querySelector('ytm-player');
  }
  function expectedDuration(p) {
    try {
      const response = p.getPlayerResponse?.();
      const expected = Number(response?.videoDetails?.lengthSeconds);
      const id = p.getVideoData?.()?.video_id;
      return expected > 0 && typeof id === 'string' && id.length > 0 &&
        response.videoDetails.videoId === id ? expected : 0;
    } catch (_) { return 0; }
  }
  function isAd(p) {
    const marked = p && (p.classList.contains('ad-showing') ||
      p.classList.contains('ad-interrupting'));
    // La duración nunca desactiva el silencio: un anuncio puede durar lo mismo.
    return !!marked;
  }
  function isAdMedia(media) {
    const p = player();
    return isAd(p) && p.contains(media);
  }
  const createGuard = (${BrowserYouTubeAdAudioGuard.factory});
  let guard = createGuard(isAdMedia);
  const seekAt = new WeakMap();
  let observer = null, timer = null, fast = null, scheduled = false, counted = false;
  let running = false, skips = 0;
  function notify() {
    if (counted) return;
    counted = true;
    try { window.flutter_inappwebview?.callHandler('nanoShieldBlocked', 1); } catch (_) {}
  }
  ${rewritePlayerData ? '''
  function prune(value) {
    try {
      if (window.__nanoPruneYouTubeAds) window.__nanoPruneYouTubeAds(value);
      else for (const k of ['adPlacements','playerAds','adSlots','adBreakHeartbeatParams'])
        if (value && typeof value === 'object') delete value[k];
    } catch (_) {}
    return value;
  }
  // También limpia valores que existieran antes de la inyección del WebView.
  for (const prop of ['ytInitialPlayerResponse','ytInitialData']) {
    try {
      let value = prune(window[prop]);
      Object.defineProperty(window, prop, {
        configurable: true, get: () => value, set: v => { value = prune(v); }
      });
    } catch (_) {}
  }''' : ''}
  function skip(p, v) {
    // El contenido principal nunca se adelanta por una clase publicitaria tardía.
    const expected = expectedDuration(p);
    if (!isAd(p) || p !== player() || !expected || !v || !Number.isFinite(v.duration) ||
        v.duration <= 0 || v.ended || v.currentTime >= v.duration - 0.1 ||
        Math.abs(v.duration - expected) < 1.25) return;
    const now = performance.now();
    if (v.seeking || now - (seekAt.get(v) || -1000) < 300) return;
    seekAt.set(v, now);
    try { v.currentTime = v.duration; skips++; } catch (_) {}
  }
  function run() {
    if (!running) return;
    const p = player(), ad = isAd(p);
    guard.refresh(p);
    if (ad) {
      notify();
      // Se decide el salto antes de acciones que puedan cambiar al contenido.
      skip(p, p.querySelector('video.html5-main-video') || p.querySelector('video'));
      // Solo botones publicitarios comprobados, nunca el salto de introducción.
      for (const button of p.querySelectorAll(
        '.ytp-ad-skip-button,.ytp-ad-skip-button-modern,.ytp-skip-ad-button,' +
        '.ytm-skip-ad-button,.ytp-ad-overlay-close-button')) {
        if (button.getClientRects().length && !button.disabled &&
            button.getAttribute('aria-disabled') !== 'true') {
          try { button.click(); } catch (_) {}
        }
      }
      try { if (typeof p?.skipAd === 'function') p.skipAd(); } catch (_) {}
      if (!fast) fast = setInterval(run, 100);
    } else {
      counted = false;
      if (fast) { clearInterval(fast); fast = null; }
    }
    window.__nanoYtAdState = { active: ad, skips, version: 6 };
    ${dataSaver ? '''
    try {
      if (p?.setPlaybackQualityRange && !p.__nanoQualitySet) {
        p.setPlaybackQualityRange('tiny','tiny'); p.__nanoQualitySet = true;
      }
    } catch (_) {}''' : ''}
  }
  function schedule() {
    if (scheduled || !running) return;
    scheduled = true;
    // Los eventos de audio también funcionan con la página en segundo plano.
    queueMicrotask(() => { scheduled = false; run(); });
  }
  const mediaEvents = ['play','playing','loadstart','loadedmetadata','durationchange',
    'volumechange','ratechange','emptied','ended'];
  function onMedia(event) {
    if (!running) return;
    if (event.target instanceof HTMLMediaElement) guard.enforce(event.target);
    schedule();
  }
  function start() {
    if (running) return;
    if (!guard) guard = createGuard(isAdMedia);
    running = true;
    observer = new MutationObserver(schedule);
    observer.observe(document.documentElement, { childList:true, subtree:true,
      attributes:true, attributeFilter:['class','src'] });
    for (const type of mediaEvents) document.addEventListener(type, onMedia, true);
    timer = setInterval(run, 600);
    run();
  }
  function stop() {
    running = false;
    observer?.disconnect(); observer = null;
    clearInterval(timer); clearInterval(fast); timer = fast = null;
    for (const type of mediaEvents) document.removeEventListener(type, onMedia, true);
    guard.stop(); guard = null;
  }
  window.addEventListener('pagehide', stop);
  window.addEventListener('pageshow', start);
  document.readyState === 'loading'
    ? document.addEventListener('DOMContentLoaded', start, {once:true}) : start();
})();
''';
}
