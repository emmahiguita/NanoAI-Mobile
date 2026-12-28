import 'dart:convert';

/// Motor de micro-scriptlets (estilo uBlock/AdGuard) y bloqueo de banners de cookies.
///
/// QUÉ HACE:
/// - Neutraliza propiedades anti-adblock comunes (`set-constant`) y bucles agresivos (`no-setInterval-if`).
/// - Oculta banners intrusivos de consentimiento de cookies (OneTrust, Cookiebot, Quantcast,
///   Didomi, FundingChoices, TrustArc) usando `adoptedStyleSheets` (seguro con Trusted Types).
/// - Restaura el scroll si un overlay bloqueado dejó `overflow: hidden` en `html`/`body`.
///
/// CÓMO SE CONECTA:
/// - Inyectado en `AT_DOCUMENT_START` por `BrowserShieldUserScripts` bajo el grupo `scriptGroup`.
abstract final class BrowserScriptletsEngine {
  static const String scriptGroup = 'nano_scriptlets_engine';

  /// Selectores cosméticos de banners de cookies y muros de consentimiento (Cookiecrumbler / Annoyances).
  static const String cookieBannerSelectors =
      '#onetrust-banner-sdk, #onetrust-consent-sdk, .onetrust-pc-dark-filter, '
      '#CybotCookiebotDialog, #CybotCookiebotDialogBodyUnderlay, '
      '.qc-cmp2-container, .fc-consent-root, .fc-dialog-overlay, '
      '#didomi-host, #didomi-popup, .didomi-popup-backdrop, '
      '.truste_overlay, .truste_box_overlay, #sp_message_container_, '
      '[id^="sp_message_container_"], [class*="cookie-banner"], '
      '[id*="cookie-banner"], [class*="cookie-consent"], [id*="cookie-consent"], '
      '.cc-window, .cc-banner, #cmpbox, #cmpbox2, .cky-consent-container';

  /// Construye el script combinado de scriptlets anti-adblock y bloqueo opcional de banners de cookies.
  static String build({required bool blockCookieBanners}) {
    final bannerCss = blockCookieBanners
        ? '$cookieBannerSelectors{display:none!important;visibility:hidden!important;pointer-events:none!important;}'
        : '';
    return '''
(function() {
  if (window.__nanoScriptletsActive) return;
  window.__nanoScriptletsActive = true;
  const rawHost = (location.hostname || '').toLowerCase();
  const host = rawHost || (() => { try { return (window.top?.location?.hostname || '').toLowerCase(); } catch (_) { return ''; } })();
  const isYouTube =
    host === 'youtube.com' || host.endsWith('.youtube.com') ||
    host === 'youtube-nocookie.com' || host.endsWith('.youtube-nocookie.com');
  // YouTube cuenta con su propio interceptor y skipper; no parchear setInterval/window allí.
  if (isYouTube) return;

  // 1. Scriptlet set-constant: neutraliza banderas anti-adblock conocidas sin romper la página.
  function setConstant(prop, val) {
    try {
      Object.defineProperty(window, prop, {
        get: () => val,
        set: () => {},
        configurable: true
      });
    } catch (_) {}
  }
  const noop = function() {};
  setConstant('canRunAds', true);
  setConstant('isAdBlockActive', false);
  setConstant('adblockDetected', false);
  setConstant('adBlockDetected', false);
  setConstant('__adblock_detected', false);
  setConstant('blockAdBlock', { on: noop, onDetected: noop, onNotDetected: (fn) => { try { fn(); } catch (_) {} }, check: noop, setOption: noop });
  setConstant('fuckAdBlock', window.blockAdBlock);

  // 2. Scriptlet no-setInterval-if: frena bucles de detección anti-adblock invasivos.
  try {
    const antiAdblockRx = /(?:fuckadblock|blockadblock|adblockDetected|detectAdBlock|babasbm)/i;
    const origSetInterval = window.setInterval;
    window.setInterval = function(fn, delay) {
      const src = typeof fn === 'function' ? Function.prototype.toString.call(fn) : String(fn || '');
      if (antiAdblockRx.test(src)) return 0;
      return origSetInterval.apply(this, arguments);
    };
  } catch (_) {}

  // 3. Bloqueo de banners de cookies (Trusted-Types-safe) y desbloqueo de scroll.
  ${blockCookieBanners ? '''
  try {
    const css = ${jsonEncode(bannerCss)};
    const sheet = new CSSStyleSheet();
    sheet.replaceSync(css);
    document.adoptedStyleSheets = [...(document.adoptedStyleSheets || []), sheet];
  } catch (_) {
    const inject = () => {
      try {
        if (document.getElementById('__nano_cookie_hide')) return;
        const st = document.createElement('style');
        st.id = '__nano_cookie_hide';
        st.textContent = ${jsonEncode(bannerCss)};
        (document.head || document.documentElement)?.appendChild(st);
      } catch (_) {}
    };
    if (document.head || document.documentElement) inject();
    else document.addEventListener('DOMContentLoaded', inject, { once: true });
  }
  const unlockScroll = () => {
    try {
      const html = document.documentElement;
      const body = document.body;
      // Usa overflow-y: visible en lugar de overflow: auto para evitar contenedores de scroll dobles.
      if (html && getComputedStyle(html).overflowY === 'hidden') html.style.setProperty('overflow-y', 'visible', 'important');
      if (body && getComputedStyle(body).overflowY === 'hidden') body.style.setProperty('overflow-y', 'visible', 'important');
    } catch (_) {}
  };
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', () => setTimeout(unlockScroll, 450), { once: true });
  } else {
    setTimeout(unlockScroll, 450);
  }
  ''' : ''}
})();
''';
  }
}
