// browser_social_adblock_script.dart — Filtro cosmético first-party para redes sociales.
//
// QUÉ HACE:
// Oculta tarjetas de anuncios nativos/patrocinados en Facebook, Instagram, Threads, X/Twitter,
// TikTok, Reddit y LinkedIn que los bloqueadores de dominios de terceros no pueden filtrar.
//
// CÓMO FUNCIONA:
// Se activa únicamente en dominios de redes sociales con un `MutationObserver` acotado por
// `requestAnimationFrame` + throttle de 180 ms, ocultando contenedores (`display:none!important`)
// sin usar `innerHTML` (compatible con Trusted Types) y limpiándose en `pagehide`.
//
// POR QUÉ EXISTE:
// Complementa el motor Rust Brave/EasyList y el interceptor de YouTube para navegar sin anuncios.
library;

import 'dart:convert';

abstract final class BrowserSocialAdblockScript {
  static const String scriptGroup = 'nano_social_adblock';

  /// Script ligero de ocultación de anuncios y personalización local por gustos (ES/EN/PT/FR).
  static String build({
    List<String> boostTopics = const [],
    List<String> muteTopics = const [],
  }) {
    final boostJson = jsonEncode(boostTopics.where((t) => t.trim().isNotEmpty).take(24).toList());
    final muteJson = jsonEncode(muteTopics.where((t) => t.trim().isNotEmpty).take(24).toList());
    return 'const __NANO_BOOST = $boostJson, __NANO_MUTE = $muteJson;\n'
        r'''
(function() {
  if (window.top !== window || window.__nanoSocialAdblockInstalled) return;
  const BOOST = __NANO_BOOST.map(s => s.toLowerCase());
  const MUTE = __NANO_MUTE.map(s => s.toLowerCase());
  const host = (location.hostname || '').toLowerCase();
  const match = (d) => host === d || host.endsWith('.' + d);
  const site =
    match('facebook.com') ? 'fb' :
    (match('instagram.com') || match('threads.net')) ? 'ig' :
    (match('x.com') || match('twitter.com')) ? 'x' :
    match('reddit.com') ? 'rd' :
    match('tiktok.com') ? 'tt' :
    match('linkedin.com') ? 'li' : '';
  if (!site) return;
  window.__nanoSocialAdblockInstalled = true;

  const AD_LABEL = /^(publicidad|patrocinado|sponsored|promoted|promocionado|anuncio|ad|pub|anzeige)$/i;
  const CARD_SEL = {
    fb: 'div[role="article"], div[data-pagelet^="FeedUnit"]',
    ig: 'article',
    x: 'article[data-testid="tweet"], div[data-testid="cellInnerDiv"]',
    rd: 'shreddit-ad-post, shreddit-comments-page-ad, shreddit-sidebar-ad, article',
    tt: 'div[data-e2e="recommend-list-item-container"], div[class*="DivItemContainer"]',
    li: 'div.feed-shared-update-v2, article'
  }[site];

  function notify(n) {
    try {
      if (n > 0 && window.flutter_inappwebview?.callHandler) {
        window.flutter_inappwebview.callHandler('nanoShieldBlocked', n);
      }
    } catch (_) {}
  }

  function isSponsoredCard(card) {
    if (!card || card.dataset.nanoAdHidden === '1') return false;
    const tag = card.tagName;
    if (tag === 'SHREDDIT-AD-POST' || tag === 'SHREDDIT-COMMENTS-PAGE-AD' || tag === 'SHREDDIT-SIDEBAR-AD') {
      return true;
    }
    if (site === 'x' && card.querySelector('[data-testid="placementTracking"]')) return true;
    // Busca etiquetas cortas de "Publicidad / Sponsored / Promoted" en cabecera de la tarjeta.
    const nodes = card.querySelectorAll('span, a, div[role="button"], p');
    const limit = Math.min(nodes.length, 45);
    for (let i = 0; i < limit; i++) {
      const el = nodes[i];
      if (el.children && el.children.length > 2) continue;
      const txt = (el.textContent || '').trim();
      if (!txt || txt.length > 24) continue;
      if (AD_LABEL.test(txt)) return true;
      const aria = (el.getAttribute && el.getAttribute('aria-label') || '').trim();
      if (aria && aria.length <= 24 && AD_LABEL.test(aria)) return true;
    }
    return false;
  }

  const seen = new WeakMap();
  let scheduled = false;
  let lastRun = 0;
  function sweep() {
    scheduled = false;
    lastRun = Date.now();
    let hidden = 0;
    const cards = document.querySelectorAll(CARD_SEL);
    for (let i = 0; i < cards.length; i++) {
      const card = cards[i];
      const fp = (card.innerText || '').slice(0, 140);
      if (seen.get(card) === fp) continue;
      seen.set(card, fp);
      const low = fp.toLowerCase();
      const muted = MUTE.length > 0 && MUTE.some(k => low.includes(k));
      if (isSponsoredCard(card) || muted) {
        card.dataset.nanoAdHidden = '1';
        card.setAttribute('hidden', '');
        card.setAttribute('aria-hidden', 'true');
        card.style.setProperty('display', 'none', 'important');
        hidden++;
      } else if (BOOST.length > 0 && BOOST.some(k => low.includes(k))) {
        card.dataset.nanoPriority = '1';
        card.style.outline = '2px solid rgba(56, 189, 248, 0.65)';
      }
    }
    notify(hidden);
  }

  function schedule() {
    if (scheduled) return;
    scheduled = true;
    const wait = Math.max(0, 180 - (Date.now() - lastRun));
    setTimeout(() => requestAnimationFrame(sweep), wait);
  }

  const obs = new MutationObserver(schedule);
  const start = () => {
    sweep();
    if (document.body) obs.observe(document.body, { childList: true, subtree: true });
  };
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', start, { once: true });
  } else {
    start();
  }
  window.addEventListener('pagehide', () => obs.disconnect(), { once: true });
})();
''';
  }
}
