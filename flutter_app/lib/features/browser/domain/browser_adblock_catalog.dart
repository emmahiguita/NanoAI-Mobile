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
    'analytics.twitter.com',
    'analytics.tiktok.com',
    'ads.tiktok.com',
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
  };

  /// Parámetros de seguimiento que invaden la privacidad del usuario en enlaces externos.
  static const Set<String> trackingQueryParams = {
    'utm_source',
    'utm_medium',
    'utm_campaign',
    'utm_term',
    'utm_content',
    'fbclid',
    'gclid',
    'dclid',
    'msclkid',
    'twclid',
    'mc_cid',
    'mc_eid',
    'yclid',
    '_hsenc',
    '_hsmi',
  };

  /// Selectores CSS cosméticos que suprimen cajas de anuncios, espacios vacíos y banners en YouTube.
  static const String cosmeticSelectors =
      'ins.adsbygoogle, [id^="google_ads_iframe_"], [id^="div-gpt-ad"], '
      '[class*="taboola-"], [class*="outbrain-"], .ad-banner, .ad-slot, '
      '.advertisement-container, [data-ad-client], [data-ad-slot], '
      // Selectores cosméticos para YouTube Web / Mobile
      'ytd-ad-slot-renderer, ytd-in-feed-ad-layout-renderer, '
      'ytm-promoted-sparkles-web-renderer, ytm-companion-ad-renderer, '
      '#player-ads, #masthead-ad, .ytp-ad-module, .ytp-ad-overlay-container, '
      'ytd-promoted-video-renderer, ytd-compact-promoted-video-renderer, '
      'ytd-display-ad-renderer, ytm-promoted-video-renderer, '
      'ytm-companion-slot, .ytp-ad-message-container, .ytm-ad-overlay';

  /// Expresión regular para interceptar rutas de scripts de anuncios incrustados en primer plano.
  static final RegExp adPathRegex = RegExp(
    r'(\/pagead\/|\/adserver\/|\/ads\/|\/doubleclick\/|\/api\/stats\/ads|\/ptracking|\/get_midroll_info|\/fbevents\.js|\/analytics\.js|\/gtm\.js)',
    caseSensitive: false,
  );
}
