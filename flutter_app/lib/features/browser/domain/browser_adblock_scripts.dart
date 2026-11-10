// QUÉ: Scripts JS de bloqueo de anuncios estilo Brave/uBlock y ahorro de datos para Nano Browser.
// CÓMO: buildShieldScript = anti-rastreo + fingerprinting;
//       buildYouTubeAdSkipperScript = defuse ytInitialPlayerResponse + ytInitialData + ytplayer.config,
//       hook yt.playerConfig, skip ultrarrápido adaptativo 80ms/600ms, CSS instantáneo.
// POR QUÉ: Ataque en capas: (1) evitar que el player cargue ads, (2) saltar cualquier ad que escape,
//          todo en < 50ms sin saturar el hilo JS ni el MethodChannel Flutter (< 200 líneas).

abstract final class BrowserAdblockScripts {
  /// Anti-rastreo + anti-fingerprinting inyectado como UserScript AT_DOCUMENT_START.
  static String buildShieldScript({
    required bool antiFingerprinting,
    bool dataSaver = false,
  }) => '''
(function() {
  if (window.__nanoShieldActive) return;
  window.__nanoShieldActive = true;
  const blockedHosts = [
    'doubleclick.net','googlesyndication.com','googleadservices.com',
    'google-analytics.com','googletagmanager.com','taboola.com',
    'outbrain.com','criteo.com','hotjar.com','clarity.ms',
    'scorecardresearch.com','adnxs.com','adsrvr.org'
  ];
  function isTracker(url) {
    try {
      const u = new URL(url, location.href);
      return blockedHosts.some(d => u.hostname === d || u.hostname.endsWith('.' + d));
    } catch (_) { return false; }
  }
  function notifyBlocked(n) {
    try {
      if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler)
        window.flutter_inappwebview.callHandler('nanoShieldBlocked', n || 1);
    } catch (_) {}
  }
  if (navigator.sendBeacon) {
    const origBeacon = navigator.sendBeacon.bind(navigator);
    navigator.sendBeacon = function(url, data) {
      if (isTracker(url)) { notifyBlocked(1); return true; }
      return origBeacon(url, data);
    };
  }
  ${antiFingerprinting ? '''
  try {
    Object.defineProperty(navigator, 'globalPrivacyControl', { value: true, configurable: false });
    Object.defineProperty(navigator, 'doNotTrack', { value: '1', configurable: false });
    if (navigator.getBattery) { delete Navigator.prototype.getBattery; }
  } catch (_) {}
  ''' : ''}
  ${dataSaver ? '''
  try {
    if (navigator.connection)
      Object.defineProperty(navigator.connection, 'saveData', { value: true, configurable: false });
  } catch (_) {}
  ''' : ''}
})();
''';

  /// Skip ultrarrápido v3: defuse ytInitialPlayerResponse + ytInitialData + ytplayer.config,
  /// hook yt.playerConfig, sondeo adaptativo 80ms/600ms, MutationObserver enfocado en player.
  /// Ataque en 4 capas: evitar carga del ad → ocultar visualmente → saltar → restaurar.
  static String buildYouTubeAdSkipperScript({bool dataSaver = false}) => '''
(function() {
  if (window.__nanoYtSkipperInstalled) return;
  window.__nanoYtSkipperInstalled = true;

  // CAPA 1: Defuse de estructuras de datos de ads antes de que el player las consuma.
  // Intercepta ytInitialPlayerResponse, ytInitialData y ytplayer.config (3 vectores distintos).
  function _defuseAdData(v) {
    if (!v || typeof v !== 'object') return v;
    delete v.adPlacements; delete v.adSlots; delete v.playerAds;
    delete v.adBreakHeartbeatParams; delete v.auxiliaryUi;
    if (v.playerConfig) { delete v.playerConfig.adBreakHeartbeatParams; }
    return v;
  }
  try {
    let _pr = window.ytInitialPlayerResponse;
    Object.defineProperty(window, 'ytInitialPlayerResponse',
      { get: () => _pr, set: v => { _pr = _defuseAdData(v); }, configurable: true });
  } catch(_) {}
  try {
    let _id = window.ytInitialData;
    Object.defineProperty(window, 'ytInitialData',
      { get: () => _id, set: v => { _id = _defuseAdData(v); }, configurable: true });
  } catch(_) {}
  try {
    // ytplayer.config es la config legacy del player (pre-Polymer).
    let _yp = window.ytplayer;
    Object.defineProperty(window, 'ytplayer', {
      get: () => _yp,
      set: v => { if (v && v.config) _defuseAdData(v.config); _yp = v; },
      configurable: true
    });
  } catch(_) {}

  // CAPA 2: CSS instantáneo — oculta el overlay visual del anuncio antes del repaint.
  try {
    const st = document.createElement('style');
    st.textContent = [
      '.ytp-ad-player-overlay-layout{visibility:hidden!important}',
      '.ytp-ad-text-overlay{display:none!important}',
      '.ytp-ad-image-overlay{display:none!important}',
      '.ytp-ce-element{display:none!important}',
    ].join('');
    document.head ? document.head.appendChild(st) :
      document.addEventListener('DOMContentLoaded', () => document.head.appendChild(st), {once:true});
  } catch(_) {}

  const skipSelectors = [
    '.ytp-ad-skip-button', '.ytp-ad-skip-button-modern', '.ytp-skip-ad-button',
    '.ytp-ad-overlay-close-button', '.ytm-skip-ad-button',
    '[class*="skip-ad"]', '[id*="skip-ad"]'
  ];
  const clicked = new WeakSet();
  let adCounted = false;
  let fastHandle = null;

  function notifyOnce() {
    if (adCounted) return; adCounted = true;
    try { window.flutter_inappwebview?.callHandler('nanoShieldBlocked', 1); } catch (_) {}
  }

  // CAPA 3: Skipper activo — acelera el video del ad y dispara el botón skip.
  function runSkipper() {
    for (const sel of skipSelectors) {
      document.querySelectorAll(sel).forEach(btn => {
        if (!clicked.has(btn) && btn.offsetParent !== null) {
          clicked.add(btn); btn.click(); notifyOnce();
        }
      });
    }
    // Elimina diálogos anti-adblock (enforcement / mealbar).
    const ab = document.querySelector('ytd-enforcement-message-view-model, .yt-mealbar-promo-renderer');
    if (ab) { ab.remove(); document.querySelector('video')?.play().catch(() => {}); }

    const player = document.querySelector('.html5-video-player, #movie_player');
    const isAd = !!player && (
      player.classList.contains('ad-showing') ||
      player.classList.contains('ad-interrupting') ||
      !!document.querySelector('.ytp-ad-player-overlay')
    );
    const video = document.querySelector('video');
    if (!video) return;

    if (isAd) {
      if (!video.__nanoAdMuted) { video.__nanoAdMuted = !video.muted; video.muted = true; }
      video.playbackRate = 16;
      const d = video.duration;
      if (Number.isFinite(d) && d > 0) video.currentTime = d - 0.05;
      if (Number.isFinite(d) && d > 0 && video.currentTime >= d - 0.1)
        video.dispatchEvent(new Event('ended', { bubbles: true }));
      notifyOnce();
      if (!fastHandle) fastHandle = setInterval(runSkipper, 80);
    } else {
      // CAPA 4: Restaurar estado normal después del ad.
      if (video.playbackRate === 16) video.playbackRate = 1;
      if (video.__nanoAdMuted) { video.muted = false; video.__nanoAdMuted = false; }
      adCounted = false;
      if (fastHandle) { clearInterval(fastHandle); fastHandle = null; }
    }
    ${dataSaver ? '''
    if (player && player.setPlaybackQualityRange && !player.__nanoQualitySet) {
      try { player.setPlaybackQualityRange('tiny','tiny'); player.__nanoQualitySet=true; } catch(_) {}
    }''' : ''}
  }

  setInterval(runSkipper, 600);

  let scheduled = false;
  const schedule = () => {
    if (scheduled) return; scheduled = true;
    requestAnimationFrame(() => { scheduled = false; runSkipper(); });
  };
  function attachObserver() {
    const target = document.querySelector('#player, #movie_player, ytd-player') || document.body;
    try {
      new MutationObserver(schedule).observe(target, {
        childList: true, subtree: true, attributes: true,
        attributeFilter: ['class', 'src']
      });
    } catch (_) {}
  }
  if (document.readyState === 'loading')
    document.addEventListener('DOMContentLoaded', attachObserver, {once: true});
  else attachObserver();
})();
''';
}
