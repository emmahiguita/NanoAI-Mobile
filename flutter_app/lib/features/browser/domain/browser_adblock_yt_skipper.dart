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
  if (window.__nanoYtSkipperVersion === 7) return;
  window.__nanoYtSkipperInstalled = true;
  window.__nanoYtSkipperVersion = 7;
  // El contenedor móvil puede preceder en el DOM al reproductor real.
  function player() {
    return document.getElementById('movie_player') ||
      document.querySelector('.html5-video-player') || document.querySelector('ytm-player');
  }
  function isAd(p) {
    if (!p) return false;
    if (p.classList.contains('ad-showing') || p.classList.contains('ad-interrupting')) return true;
    try { return !!p.getStatsForNerds?.()?.debug_info?.startsWith('SSAP, AD'); } catch (_) { return false; }
  }
  function isAdMedia(media) {
    const p = player();
    return isAd(p) && p.contains(media);
  }
  const createGuard = (${BrowserYouTubeAdAudioGuard.factory});
  let guard = createGuard(isAdMedia);
  let observer = null, observedNode = null, timer = null, fast = null, throttle = null, counted = false;
  let running = false, skips = 0, lastGoodSec = 0;
  function notify() {
    if (counted) return;
    counted = true;
    try { window.flutter_inappwebview?.callHandler('nanoShieldBlocked', 1); } catch (_) {}
  }
  ${rewritePlayerData ? '''
  // En www.youtube.com (Desktop) mutar ytInitialPlayerResponse/ytInitialData dispara
  // "Se produjo un error. Actualizar"; allí el salto 16x + cosmética limpia anuncios sin romper el player.
  if (host !== 'www.youtube.com') {
    function prune(value) {
      try {
        if (window.__nanoPruneYouTubeAds) window.__nanoPruneYouTubeAds(value);
        else for (const k of ['adPlacements','playerAds','adSlots','adBreakHeartbeatParams'])
          if (value && typeof value === 'object') delete value[k];
      } catch (_) {}
      return value;
    }
    for (const prop of ['ytInitialPlayerResponse','ytInitialData']) {
      try {
        let value = prune(window[prop]);
        Object.defineProperty(window, prop, {
          configurable: true, get: () => value, set: v => { value = prune(v); }
        });
      } catch (_) {}
    }
  }''' : ''}
  const ytCleanCss = '.ytp-ad-player-overlay-layout,.ytp-ad-player-overlay,.ytp-ad-text-overlay,.ytp-ad-image-overlay,.ytp-ce-element,ytm-ad-slot-renderer,ad-slot-renderer,lazy-list>ad-slot-renderer,ytm-rich-item-renderer:has(>ad-slot-renderer),ytm-paid-content-overlay-renderer,ytm-promoted-sparkles-web-renderer,ytm-promoted-video-renderer,ytm-statement-banner-renderer,ytm-companion-slot-renderer,ytd-ad-slot-renderer,ytd-rich-item-renderer:has(>#content>ytd-ad-slot-renderer),ytd-search-pyv-renderer,ytd-in-feed-ad-layout-renderer,ytd-banner-promo-renderer,ytm-app-banner-renderer,.ytm-app-banner-renderer,ytm-upsell-dialog-renderer,.mobile-topbar-header-upsell,ytm-open-app-button,#app-banner,.open-in-app-dialog,ytd-enforcement-message-view-model,yt-mealbar-promo-renderer{display:none!important;pointer-events:none!important;}.ytm-skip-ad-button{opacity:1!important;pointer-events:auto!important;}ytm-app{overflow-x:clip!important;}#player-container-id,ytm-player,.player-container{max-width:100%!important;}ytm-player video{max-width:100%!important;object-fit:contain!important;}.html5-video-player.ad-showing,.html5-video-player.ad-interrupting,#movie_player.ad-showing,#movie_player.ad-interrupting,ytm-player.ad-showing,ytm-player.ad-interrupting{visibility:hidden!important;}[class*="ytp-ad"],[class*="ytm-ad"]{display:none!important;pointer-events:none!important;}ytd-engagement-panel-section-list-renderer[target-id*="ads"],[aria-label*="Patrocinado"],[aria-label*="Sponsored"],ytd-ad-slot-renderer,ytd-promoted-sparkles-text-search-renderer{display:none!important;}';
  try {
    const sheet = new CSSStyleSheet();
    sheet.replaceSync(ytCleanCss);
    document.adoptedStyleSheets = [...document.adoptedStyleSheets, sheet];
  } catch (_) {
    try {
      const st = document.createElement('style');
      st.id = '__nano_yt_clean';
      st.textContent = ytCleanCss;
      (document.head || document.documentElement).appendChild(st);
    } catch (_) {}
  }
  function restoreRate(v) {
    if (!v || (!v.__nanoAdBoosted && v.playbackRate !== 16)) return;
    v.__nanoAdBoosted = false;
    try { v.playbackRate = v.__nanoPrevRate || 1; } catch (_) {}
  }
  function skip(p, v) {
    // No altera v.currentTime para evitar starvation del decodificador nativo.
    if (!isAd(p) || p !== player() || !v) return;
    try {
      if (!v.__nanoAdBoosted) {
        v.__nanoPrevRate = (v.playbackRate > 0 && v.playbackRate <= 2) ? v.playbackRate : 1;
        v.__nanoAdBoosted = true;
      }
      v.muted = true;
      // Salta al final del anuncio (<0.15s) para no recalentar MediaCodec decodificando anuncios.
      if (Number.isFinite(v.duration) && v.duration > 0.5 && v.duration < 300 && v.currentTime < v.duration - 0.15) v.currentTime = v.duration - 0.1;
      else if (v.playbackRate < 4) v.playbackRate = 4;
    } catch (_) {}
    skips++;
  }
  function run() {
    if (!running) return;
    const p = player(), ad = isAd(p);
    guard.refresh(p);
    const v = p?.querySelector('video.html5-main-video') || p?.querySelector('video');
    if (ad) {
      notify();
      skip(p, v);
      for (const button of p.querySelectorAll(
        '.ytp-ad-skip-button,.ytp-ad-skip-button-modern,.ytp-skip-ad-button,' +
        '.ytm-skip-ad-button,.ytp-ad-overlay-close-button')) {
        if (button.getClientRects().length && !button.disabled &&
            button.getAttribute('aria-disabled') !== 'true') {
          try { button.click(); } catch (_) {}
        }
      }
      try { if (typeof p?.skipAd === 'function') p.skipAd(); } catch (_) {}
      if (!fast) fast = setInterval(run, 180);
    } else {
      restoreRate(v);
      counted = false;
      if (fast) { clearInterval(fast); fast = null; }
      if (v && Number.isFinite(v.currentTime) && v.currentTime > 1) lastGoodSec = Math.floor(v.currentTime);
      const err = document.querySelector('.ytp-error .ytp-error-content-wrap-reason');
      if (err && err.getClientRects().length) {
        const vid = new URLSearchParams(location.search).get('v') || '';
        const key = '__nanoYtErrRecover_' + vid;
        const last = Number(sessionStorage.getItem(key) || 0);
        if (vid && Date.now() - last > 30000) {
          sessionStorage.setItem(key, String(Date.now()));
          const sec = lastGoodSec || Math.max(0, Math.floor(v?.currentTime || 0));
          try { if (typeof p?.loadVideoById === 'function') p.loadVideoById({ videoId: vid, startSeconds: sec }); else location.reload(); } catch (_) {}
        }
      }
    }
    bindObserver(p);
    window.__nanoYtAdState = { active: ad, skips, version: 6 };
    ${dataSaver ? '''
    try {
      const vid = (typeof p?.getVideoData === 'function'
        ? p.getVideoData()?.video_id : '') || location.href;
      if (!(window.__nanoNativeHidden?.() || document.hidden) && p?.setPlaybackQualityRange && p.__nanoQualityVid !== vid) {
        p.setPlaybackQualityRange('small', 'small');
        p.__nanoQualityVid = vid;
      }
    } catch (_) {}''' : ''}
  }
  function bindObserver(p) {
    const target = p || document.body || document.documentElement;
    if (!observer || !target || target === observedNode) return;
    observer.disconnect();
    observedNode = target;
    // Solo observa atributos del reproductor para no disparar en cada tick del DOM SPA.
    observer.observe(target, p
      ? { attributes:true, attributeFilter:['class'], childList:true, subtree:false }
      : { childList:true, subtree:true });
  }
  function schedule() {
    if (throttle || !running) return;
    // Agrupa ráfagas de mutaciones SPA en un solo ciclo de 150ms sin saturar el hilo UI.
    throttle = setTimeout(() => { throttle = null; run(); }, 150);
  }
  const mediaEvents = ['play','playing','loadstart','loadedmetadata','durationchange',
    'volumechange','ratechange','emptied','ended'];
  function onMedia(event) {
    if (!running) return;
    if (event.target instanceof HTMLMediaElement) {
      guard.enforce(event.target);
      if (!isAdMedia(event.target)) restoreRate(event.target);
    }
    schedule();
  }
  function start() {
    if (running) return;
    if (!guard) guard = createGuard(isAdMedia);
    running = true;
    observer = new MutationObserver(() => {
      if (isAd(player())) { run(); return; }
      schedule();
    });
    bindObserver(player());
    for (const type of mediaEvents) document.addEventListener(type, onMedia, true);
    window.addEventListener('yt-navigate-finish', schedule);
    // 4.5s de respaldo pasivo: MutationObserver y eventos media detectan anuncios al instante.
    timer = setInterval(run, 4500);
    run();
  }
  function stop() {
    running = false;
    observer?.disconnect(); observer = null; observedNode = null;
    clearTimeout(throttle); throttle = null;
    clearInterval(timer); clearInterval(fast); timer = fast = null;
    for (const type of mediaEvents) document.removeEventListener(type, onMedia, true);
    window.removeEventListener('yt-navigate-finish', schedule);
    guard?.stop(); guard = null;
  }
  window.addEventListener('pagehide', stop);
  window.addEventListener('pageshow', start);
  document.readyState === 'loading'
    ? document.addEventListener('DOMContentLoaded', start, {once:true}) : start();
})();
''';
}
