// QUÉ: Script JS del skipper de anuncios de YouTube v4 para Nano Browser.
// CÓMO: 4 capas independientes con try/catch aislado para sobrevivir errores parciales:
//       (1) Defuse ytInitialPlayerResponse/ytInitialData/ytplayer.config,
//       (2) CSS via adoptedStyleSheets (Trusted-Types-safe, sin innerHTML/textContent),
//       (3) Skipper activo con detección YT Desktop + Mobile, polling 50ms/600ms adaptativo,
//       (4) Restauración de estado del video post-ad.
// POR QUÉ: v3 crasheaba en m.youtube.com porque st.textContent viola la Trusted Types Policy
//          de YouTube. v4 usa CSSStyleSheet.insertRule() y aísla cada capa en su propio try/catch.

abstract final class BrowserAdblockYtSkipper {
  /// Script del skipper v4 — Trusted-Types-safe, 4 capas aisladas.
  /// [dataSaver] activa calidad mínima ('tiny') para ahorrar datos en música.
  static String buildScript({bool dataSaver = false}) => '''
(function() {
  // Autolimitado a YouTube: permite inyectarlo en todas las cargas sin coste en otros sitios.
  const _h = location.hostname;
  if (!(_h === 'youtube.com' || _h.endsWith('.youtube.com') ||
        _h.endsWith('youtube-nocookie.com'))) return;
  if (window.__nanoYtSkipperInstalled) return;
  window.__nanoYtSkipperInstalled = true;

  // CAPA 1: Defuse de estructuras de datos de ads (solo delete, sin innerHTML).
  function _dfz(v) {
    if (!v || typeof v !== 'object') return v;
    ['adPlacements','adSlots','playerAds','adBreakHeartbeatParams','auxiliaryUi'].forEach(k => {
      try { delete v[k]; } catch(_) {}
    });
    try { if (v.playerConfig) delete v.playerConfig.adBreakHeartbeatParams; } catch(_) {}
    return v;
  }
  [['ytInitialPlayerResponse'],['ytInitialData'],['ytplayer','config']].forEach(([prop, sub]) => {
    try {
      let _v = window[prop];
      Object.defineProperty(window, prop, {
        get: () => _v,
        set: w => { _v = sub ? (w && _dfz(w[sub]), w) : _dfz(w); },
        configurable: true
      });
    } catch(_) {}
  });

  // CAPA 2: CSS Trusted-Types-safe via adoptedStyleSheets (no toca innerHTML/textContent).
  const AD_CSS = [
    '.ytp-ad-player-overlay-layout{visibility:hidden!important}',
    '.ytp-ad-player-overlay{visibility:hidden!important}',
    '.ytp-ad-text-overlay{display:none!important}',
    '.ytp-ad-image-overlay{display:none!important}',
    '.ytp-ce-element{display:none!important}',
    '.ytm-skip-ad-button{opacity:1!important;pointer-events:auto!important}',
  ];
  try {
    const sh = new CSSStyleSheet();
    AD_CSS.forEach(r => { try { sh.insertRule(r); } catch(_) {} });
    document.adoptedStyleSheets = [...(document.adoptedStyleSheets || []), sh];
  } catch(_) {
    try {
      const s = document.styleSheets[0];
      if (s && s.insertRule)
        AD_CSS.slice(0,2).forEach(r => { try { s.insertRule(r, 0); } catch(_) {} });
    } catch(_) {}
  }

  const SKIP_SEL = [
    '.ytp-ad-skip-button','.ytp-ad-skip-button-modern','.ytp-skip-ad-button',
    '.ytp-ad-overlay-close-button','.ytm-skip-ad-button__text',
    '[class*="skip-ad"]','[id*="skip-ad"]','.ytp-skip-intro-button'
  ];
  const clicked = new WeakSet();
  let adCounted = false, fastHandle = null;

  function notifyOnce() {
    if (adCounted) return; adCounted = true;
    try { window.flutter_inappwebview?.callHandler('nanoShieldBlocked', 1); } catch(_) {}
  }

  // CAPA 3: Skipper activo — YT Desktop + Mobile (m.youtube.com usa ytm-player).
  function runSkipper() {
    try {
      SKIP_SEL.forEach(sel => document.querySelectorAll(sel).forEach(btn => {
        if (!clicked.has(btn) && btn.offsetParent !== null) {
          clicked.add(btn); btn.click(); notifyOnce();
        }
      }));
    } catch(_) {}
    try {
      const ab = document.querySelector(
        'ytd-enforcement-message-view-model,.yt-mealbar-promo-renderer,' +
        'ytm-enforcement-message-view-model,[data-is-ad-breaking]');
      if (ab) { ab.remove(); document.querySelector('video')?.play().catch(() => {}); }
    } catch(_) {}

    let player = null, isAd = false;
    try {
      player = document.querySelector('.html5-video-player,#movie_player,ytm-player');
      isAd = !!player && (player.classList.contains('ad-showing') ||
        player.classList.contains('ad-interrupting') ||
        !!document.querySelector('.ytp-ad-player-overlay,.ytm-skip-ad-button'));
    } catch(_) {}

    const video = document.querySelector('video');
    if (!video) return;

    if (isAd) {
      try { if (!video.__nanoAdMuted) { video.__nanoAdMuted = true; video.muted = true; } } catch(_) {}
      try { video.playbackRate = 16; } catch(_) {}
      try {
        const d = video.duration;
        if (Number.isFinite(d) && d > 0) {
          video.currentTime = d;
          video.dispatchEvent(new Event('ended', {bubbles:true}));
        }
      } catch(_) {}
      // Invocar next() del player de YouTube directamente si está disponible para saltar al instante
      try {
        const p = document.getElementById('movie_player') || document.querySelector('.html5-video-player');
        if (p) {
          if (typeof p.nextVideo === 'function') p.nextVideo();
          else if (typeof p.skipAd === 'function') p.skipAd();
          else if (typeof p.stopVideo === 'function' && typeof p.playVideo === 'function') {
            // Forzar avance si quedó atascado en pantalla negra de ad
            video.currentTime = video.duration || 9999;
          }
        }
      } catch(_) {}
      notifyOnce();
      if (!fastHandle) fastHandle = setInterval(runSkipper, 40);
    } else {
      // CAPA 4: Restaurar estado normal post-ad.
      try { if (video.playbackRate === 16) video.playbackRate = 1; } catch(_) {}
      try { if (video.__nanoAdMuted) { video.muted = false; video.__nanoAdMuted = false; } } catch(_) {}
      adCounted = false;
      if (fastHandle) { clearInterval(fastHandle); fastHandle = null; }
    }
    ${dataSaver ? '''
    try {
      if (player && player.setPlaybackQualityRange && !player.__nanoQualitySet) {
        player.setPlaybackQualityRange('tiny','tiny'); player.__nanoQualitySet=true;
      }
    } catch(_) {}''' : ''}
  }

  setInterval(runSkipper, 600);
  let scheduled = false;
  const sched = () => {
    if (scheduled) return; scheduled = true;
    requestAnimationFrame(() => { scheduled = false; try { runSkipper(); } catch(_) {} });
  };
  function attach() {
    const t = document.querySelector('#player,#movie_player,ytd-player,ytm-player') || document.body;
    try { new MutationObserver(sched).observe(t,
      {childList:true,subtree:true,attributes:true,attributeFilter:['class','src','style']}); }
    catch(_) {}
  }
  document.readyState === 'loading'
    ? document.addEventListener('DOMContentLoaded', attach, {once:true})
    : attach();
})();
''';
}
