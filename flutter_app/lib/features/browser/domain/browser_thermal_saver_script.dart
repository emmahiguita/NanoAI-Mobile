/// Script JS de protección térmica y ahorro de batería en WebView para Nano Browser.
///
/// QUÉ HACE:
/// - Expone `window.__nanoSetThermalEco(on)` con `CSSStyleSheet` seguro para Trusted Types,
///   reduciendo animaciones CSS continuas y capando calidad de YouTube en carga térmica.
/// - Cuando la página pasa a segundo plano (`document.hidden`), pausa `<video>` decorativos
///   o silenciados sin detener jamás `<audio>` ni el reproductor principal de YouTube/música.
///
/// CÓMO SE CONECTA:
/// - Inyectado en `AT_DOCUMENT_START` por `BrowserShieldUserScripts` y controlado en caliente
///   por `BrowserThermalGuardNotifier` ante eventos térmicos reales de Android.
abstract final class BrowserThermalSaverScript {
  static const String scriptGroup = 'nano_thermal_saver';

  static String build({
    required bool thermalEco,
    required bool audioOnlyMusic,
    required bool batteryGuard,
  }) =>
      '''
(function() {
  const eco = ${thermalEco ? 'true' : 'false'};
  const ao = ${audioOnlyMusic ? 'true' : 'false'};
  const guard = ${batteryGuard ? 'true' : 'false'};
  window.__nanoThermalCfg = { eco, ao, guard };
  if (!eco && !guard) {
    window.__nanoSetThermalEco?.(false);
    return;
  }

  const h = location.hostname;
  const isYt = /(^|\\.)youtube(-nocookie)?\\.com\$/.test(h);

  function ensureSheet() {
    if (window.__nanoThermalSheet) return window.__nanoThermalSheet;
    try {
      const sh = new CSSStyleSheet();
      sh.replaceSync(
        '*,*::before,*::after{animation-duration:.001ms!important;' +
        'animation-iteration-count:1!important;transition-duration:.001ms!important;' +
        'scroll-behavior:auto!important;}video{image-rendering:optimizeSpeed!important;}'
      );
      window.__nanoThermalSheet = sh;
      return sh;
    } catch (_) {
      return null;
    }
  }

  window.__nanoSetThermalEco = function(on) {
    const active = !!on;
    try {
      const sh = active ? ensureSheet() : window.__nanoThermalSheet;
      if (sh && document.adoptedStyleSheets) {
        const list = Array.from(document.adoptedStyleSheets);
        const has = list.includes(sh);
        if (active && !has) {
          document.adoptedStyleSheets = [...list, sh];
        } else if (!active && has) {
          document.adoptedStyleSheets = list.filter(s => s !== sh);
        }
      }
    } catch (_) {}
    if (active && isYt) {
      try {
        const p = document.getElementById('movie_player') ||
          document.querySelector('.html5-video-player') ||
          document.querySelector('ytm-player');
        p?.setPlaybackQualityRange?.('tiny', 'tiny');
      } catch (_) {}
    }
  };

  window.__nanoSetThermalEco(eco);

  if (!window.__nanoThermalVisHooked) {
    window.__nanoThermalVisHooked = true;
    document.addEventListener('visibilitychange', function() {
      const cfg = window.__nanoThermalCfg || {};
      if (!document.hidden || (!cfg.guard && !cfg.eco)) return;
      try {
        document.querySelectorAll('video').forEach(function(v) {
          if (v.paused) return;
          const isPrimaryMusic = isYt && v.closest('#movie_player,ytm-player,.html5-video-player');
          if (v.muted || !isPrimaryMusic) v.pause();
        });
      } catch (_) {}
    }, { passive: true });
  }
})();
''';
}
