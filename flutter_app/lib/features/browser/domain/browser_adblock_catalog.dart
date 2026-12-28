/// Catálogo de reglas, dominios de anuncios y selectores cosméticos para Nano Browser.
///
/// QUÉ HACE:
/// - Agrupa dominios de redes publicitarias, telemetría y rastreadores invasivos (EasyList/EasyPrivacy).
/// - Contiene selectores CSS para erradicar espacios vacíos de banners y anuncios de video (YouTube/Google).
/// - Define parámetros de URL de seguimiento que se limpian al navegar (utm_*, fbclid, etc.).
///
/// CÓMO FUNCIONA:
/// - Utilizado por `BrowserPrivacyShieldRules` para crear los `ContentBlocker` nativos de Chromium.
/// - Inyectado en `UserScript` en AT_DOCUMENT_START para ejecutar en el motor C++ de WebView.
///
/// POR QUÉ:
/// - Separar este catálogo del motor de reglas mantiene los archivos pequeños (< 199 líneas)
///   y permite actualizar listas de bloqueo sin tocar la lógica de red.
abstract final class BrowserAdblockCatalog {
  /// Dominios principales de rastreo publicitario, telemetría y sub-redes de anuncios de vídeo.
  static const Set<String> blockedDomains = {
    // Redes publicitarias y analíticas globales
    'doubleclick.net',
    'googlesyndication.com',
    'googleadservices.com',
    'adservice.google.com',
    'pagead2.googlesyndication.com',
    'googleads.g.doubleclick.net',
    'pubads.g.doubleclick.net',
    'adclick.g.doubleclick.net',
    'google-analytics.com',
    'googletagmanager.com',
    'googletagservices.com',
    'adnxs.com',
    'adsrvr.org',
    'criteo.com',
    'criteo.net',
    'taboola.com',
    'outbrain.com',
    'scorecardresearch.com',
    'quantserve.com',
    'rubiconproject.com',
    'pubmatic.com',
    'openx.net',
    'casalemedia.com',
    'moatads.com',
    'hotjar.com',
    'clarity.ms',
    'mouseflow.com',
    'luckyorange.com',
    'freshmarketer.com',
    'ads-twitter.com',
    'ads-api.twitter.com',
    'analytics.twitter.com',
    'analytics.tiktok.com',
    'ads.tiktok.com',
    'ads-sg.tiktok.com',
    'business-api.tiktok.com',
    'mon.tiktokv.com',
    'an.facebook.com',
    'pixel.facebook.com',
    'alb.reddit.com',
    'events.redditmedia.com',
    'px.ads.linkedin.com',
    'ads.linkedin.com',
    'ct.pinterest.com',
    'log.pinterest.com',
    'media.net',
    'revcontent.com',
    'mgid.com',
    'adroll.com',
    'tr.snapchat.com',
    'sc-static.net',
    'amazon-adsystem.com',
    'adform.net',
    'smartadserver.com',
    'teads.tv',
    'popads.net',
    'popcash.net',
    'propellerads.com',
    'exoclick.com',
    'juicyads.com',
    'trafficjunky.net',
    'trafficjunky.com',
    'adtng.com',
    'adtng.net',
    'realsrv.com',
    'tsyndicate.com',
    'magsrv.com',
    'exosrv.com',
    'betteradsystem.com',
    'adsco.re',
    'onclickalgo.com',
    'hilltopads.net',
    'a-ads.com',
    // Redes publicitarias móviles, SDKs y trackers (AdGuard Mobile / Spyware 2026)
    'ads.youtube.com',
    'imasdk.googleapis.com',
    'firebaselogging-pa.googleapis.com',
    'cdn.branch.io',
    'ads-api.x.com',
    'snssdk.com',
    'appnext.com',
    'appnxt.net',
    'rayjump.com',
    'bidswitch.net',
    'sharethrough.com',
    'triplelift.com',
    'indexww.com',
    '33across.com',
    'lijit.com',
    'yieldmo.com',
    'adcolony.com',
    'unityads.unity3d.com',
    'applovin.com',
    'vungle.com',
    'inmobi.com',
  };

  /// Parámetros de seguimiento que invaden la privacidad del usuario al navegar o compartir.
  static const Set<String> trackingQueryParams = {
    'utm_source',
    'utm_medium',
    'utm_campaign',
    'utm_term',
    'utm_content',
    'fbclid',
    'gclid',
    'dclid',
    'gbraid',
    'wbraid',
    'msclkid',
    'twclid',
    'mc_cid',
    'mc_eid',
    'yclid',
    '_hsenc',
    '_hsmi',
    'igsh',
    'igshid',
    'rdt_cid',
    'tt_medium',
    'tt_content',
    'ref_src',
    'ref_url',
    'spm',
    'pp',
    'si',
  };

  /// Oculta anuncios cosméticos sin ocultar los botones para omitir el anuncio del vídeo.
  static const String cosmeticSelectors =
      'ins.adsbygoogle, [id^="google_ads_iframe_"], [id^="div-gpt-ad"], '
      '[class*="taboola-"], [class*="outbrain-"], .ad-banner, .ad-slot, '
      '.advertisement-container, [data-ad-client], [data-ad-slot], '
      '[class*="adsby"], [id*="adsby"], [class*="adOverlay"], '
      '[class*="ad-overlay"], [class*="player-ad"], [class*="video-ad"], '
      '.adsbytrafficjunky, .adsbyexoclick, .exo-ipp, .mgbox, '
      '.remove-ads, .removeAds, .ad-link, '
      'iframe[src*="adtng"], iframe[src*="trafficjunky"], '
      'iframe[src*="exoclick"], iframe[src*="juicyads"], '
      // Selectores cosméticos para YouTube Web / Mobile (sin #player-ads ni .video-ads: son señuelos anti-adblock)
      'ytd-ad-slot-renderer, ytd-in-feed-ad-layout-renderer, '
      'ytd-rich-item-renderer:has(> #content > ytd-ad-slot-renderer), '
      'ytd-search-pyv-renderer, ytm-promoted-sparkles-web-renderer, '
      'ytm-companion-ad-renderer, lazy-list > ad-slot-renderer, '
      'ytm-rich-item-renderer:has(> ad-slot-renderer), ytm-paid-content-overlay-renderer, '
      '#masthead-ad, ytd-promoted-video-renderer, ytd-compact-promoted-video-renderer, '
      'ytd-display-ad-renderer, ytm-promoted-video-renderer, '
      'ytm-companion-slot, .ytp-ad-message-container, '
      // Selectores cosméticos para AMP, redes sociales y web móvil general
      'amp-ad, amp-sticky-ad, amp-auto-ads, .mobile-sticky-ad, '
      'shreddit-ad-post, shreddit-comments-page-ad, shreddit-sidebar-ad, '
      '.promotedlink, [data-testid="placementTracking"], '
      '[aria-label="Advertisement"], [aria-label="Publicidad"], '
      '.sponsored-post, .promoted-tweet, [data-ad-banner]';

  /// Expresión regular para interceptar rutas de anuncios, VAST y popunders en primer plano.
  static final RegExp adPathRegex = RegExp(
    r'(\/pagead\/|\/adserver\/|\/ads\/|\/doubleclick\/|\/api\/stats\/ads|\/youtubei\/v1\/player\/ad_break|\/_get_ads|\/ptracking|\/get_midroll_info|\/fbevents\.js|\/analytics\.js|\/gtm\.js|\/sdk\/v1\/dd\.interstitial|\/vast\?spot=|\/aff_[cr]\?)',
    caseSensitive: false,
  );
}
