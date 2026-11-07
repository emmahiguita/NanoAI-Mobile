/// Scripts de inyección de JavaScript para bloqueo de anuncios estilo Brave y ahorro de datos.
///
/// QUÉ HACE:
/// - Inyecta un auto-skipper y defuser de anuncios de YouTube ultra-rápido (MutationObserver + defusing).
/// - Neutraliza `ytInitialPlayerResponse.adPlacements` antes de que el reproductor cargue anuncios.
/// - Salta anuncios de vídeo en 0.05s, silencia la transición y restaura velocidad normal (1x) en música.
/// - Erradica diálogos anti-adblock y fija 144p ('tiny') en YouTube para música con 90% de ahorro de datos.
///
/// CÓMO SE CONECTA:
/// - Inyectado en `BrowserWebViewSurface` como `UserScript` en `AT_DOCUMENT_START`.
/// - Reporta estadísticas de anuncios bloqueados hacia Flutter mediante el canal `nanoShieldBlocked`.
abstract final class BrowserAdblockScripts {
  /// Script de escudo inicial para interceptar balizas de rastreo y aplicar anti-fingerprinting.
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
      if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
        window.flutter_inappwebview.callHandler('nanoShieldBlocked', n || 1);
      }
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
    if (navigator.connection) {
      Object.defineProperty(navigator.connection, 'saveData', { value: true, configurable: false });
    }
  } catch (_) {}
  ''' : ''}
})();
''';

  /// Script ultra-rápido de auto-skip, defusing y anti-detección para YouTube.
  static String buildYouTubeAdSkipperScript({bool dataSaver = false}) => '''
(function() {
  if (window.__nanoYtSkipperInstalled) return;
  window.__nanoYtSkipperInstalled = true;

  // 1. Defusing de datos de anuncios en memoria antes de su procesamiento
  try {
    let _pr = window.ytInitialPlayerResponse;
    Object.defineProperty(window, 'ytInitialPlayerResponse', {
      get: () => _pr,
      set: v => {
        if (v && typeof v === 'object') {
          delete v.adPlacements; delete v.adSlots; delete v.playerAds;
        }
        _pr = v;
      },
      configurable: true
    });
  } catch(_) {}

  // Selectores de "Omitir". Se quitó '.ytp-ad-preview-text': es texto, no un botón.
  const skipSelectors = [
    '.ytp-ad-skip-button', '.ytp-ad-skip-button-modern', '.ytp-skip-ad-button',
    '.ytp-ad-overlay-close-button', '.ytm-skip-ad-button'
  ];
  const clicked = new WeakSet();   // Cada botón se pulsa una sola vez.
  let adCounted = false;           // Un anuncio cuenta 1 vez, no 5 por segundo.

  // Envía al contador de Flutter. Se llama solo al empezar cada anuncio para
  // no inundar el MethodChannel (causa real de la cola de 20 000 mensajes).
  function notifyOnce() {
    if (adCounted) return;
    adCounted = true;
    try { window.flutter_inappwebview?.callHandler('nanoShieldBlocked', 1); } catch (_) {}
  }

  function runSkipper() {
    // 2. Pulsa "Omitir" una vez por botón.
    for (const sel of skipSelectors) {
      const btn = document.querySelector(sel);
      if (btn && !clicked.has(btn)) { clicked.add(btn); btn.click(); notifyOnce(); }
    }

    // 3. Retira el aviso anti-adblock y reanuda la música si quedó en pausa.
    const antiAdblock = document.querySelector('ytd-enforcement-message-view-model');
    if (antiAdblock) {
      antiAdblock.remove();
      const v = document.querySelector('video');
      if (v && v.paused) v.play().catch(() => {});
    }

    // 4. Anuncio activo: silencia y salta UNA vez. Re-buscar en cada pasada
    //    dejaba el reproductor en BUFFERING a 16x (visto en dumpsys media_session).
    const player = document.querySelector('.html5-video-player, #movie_player');
    const isAd = !!player && (player.classList.contains('ad-showing') || player.classList.contains('ad-interrupting'));
    const video = document.querySelector('video');
    if (!video) return;

    if (isAd) {
      if (!video.__nanoAdMuted) { video.__nanoAdMuted = !video.muted; video.muted = true; }
      if (video.playbackRate !== 16) video.playbackRate = 16;
      const d = video.duration;
      if (Number.isFinite(d) && d > 0 && video.currentTime < d - 0.5) video.currentTime = d - 0.1;
      notifyOnce();
    } else {
      // Restaura solo lo que cambió el skipper; respeta el silencio del usuario.
      if (video.playbackRate === 16) video.playbackRate = 1;
      if (video.__nanoAdMuted) { video.muted = false; video.__nanoAdMuted = false; }
      adCounted = false;
    }

    ${dataSaver ? '''
    // 5. Ahorro de datos en música: resolución 144p ('tiny') conservando audio Opus al 100%
    if (player && player.setPlaybackQualityRange && !player.__nanoQualitySet) {
      try {
        player.setPlaybackQualityRange('tiny', 'tiny');
        player.__nanoQualitySet = true;
      } catch(_) {}
    }
    ''' : ''}
  }

  // Sondeo de respaldo cada 500 ms (antes 200 ms) para bajar CPU y batería.
  setInterval(runSkipper, 500);

  // Las mutaciones se agrupan en un único frame: YouTube cambia atributos
  // decenas de veces por segundo y ejecutar en cada una saturaba el hilo.
  let scheduled = false;
  const schedule = () => {
    if (scheduled) return;
    scheduled = true;
    requestAnimationFrame(() => { scheduled = false; runSkipper(); });
  };
  try {
    new MutationObserver(schedule).observe(document.documentElement, {
      childList: true, subtree: true
    });
  } catch (_) {}
})();
''';
}
