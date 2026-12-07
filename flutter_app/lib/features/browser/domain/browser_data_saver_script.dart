// browser_data_saver_script.dart — Política DOM de ahorro extremo de datos y YouTube 240p.
//
// QUÉ HACE:
// Minimiza el consumo de datos móviles sin romper páginas:
// - Activa `navigator.connection.saveData = true` y elimina `<link rel="prefetch|prerender|preload">`.
// - Reduce imágenes `srcset` 2x/3x a la variante más ligera (`1x`), reescribe miniaturas pesadas
//   de YouTube (`hq720`/`maxresdefault` → `mqdefault` ~12 KB) y fuerza `loading="lazy"`.
// - Fija YouTube en 240p (`small`, audio Opus intacto) y `preload="none"` en vídeos externos.
//
// CÓMO FUNCIONA:
// Se actualiza en vivo mediante `__nanoRefreshDataPolicy` y desconecta el `MutationObserver`
// en `pagehide` para evitar consumo en segundo plano.
//
// POR QUÉ EXISTE:
// Reduce drásticamente el consumo real del paquete de datos en redes móviles (< 199 líneas).
library;

/// Reduce la precarga, baja resolución de imágenes/vídeos y elimina tráfico especulativo en DOM.
abstract final class BrowserDataSaverScript {
  static const String scriptGroup = 'nano_data_saver';

  /// Genera una política actualizable por documento sin alterar streams ni búferes activos.
  static String build({
    required bool dataSaver,
    required bool audioOnlyMusic,
  }) =>
      '(function(ds, music) {'
      r'''
  window.__nanoDataPolicyCfg = { ds: !!ds, music: !!music };
  if (window.__nanoDataPolicyInstalled) {
    window.__nanoRefreshDataPolicy?.();
    return;
  }
  window.__nanoDataPolicyInstalled = true;
  const youtube = /(^|\.)youtube(-nocookie)?\.com$/.test(location.hostname);

  function syncSaveDataFlag() {
    try {
      if (navigator.connection) {
        Object.defineProperty(navigator.connection, 'saveData', {
          get: () => !!window.__nanoDataPolicyCfg?.ds,
          configurable: true
        });
      }
    } catch (_) {}
  }
  syncSaveDataFlag();

  function pickSmallestSrc(srcset) {
    if (!srcset) return '';
    let bestUrl = '', bestScore = Infinity;
    for (const part of srcset.split(',')) {
      const segs = part.trim().split(/\s+/);
      if (!segs[0]) continue;
      const desc = segs[1] || '1x';
      const num = parseFloat(desc) || 1;
      const score = desc.endsWith('w') ? num : (num * 400);
      if (score < bestScore) { bestScore = score; bestUrl = segs[0]; }
    }
    return bestUrl;
  }

  function stripSpeculativeLinks(root) {
    if (!root || !window.__nanoDataPolicyCfg?.ds) return;
    root.querySelectorAll?.('link[rel="prefetch"],link[rel="prerender"],link[rel="preload"][as="image"],link[rel="preload"][as="font"],link[rel="preload"][as="video"]')
      .forEach(el => { try { el.remove(); } catch (_) {} });
  }

  function prepare(node) {
    const cfg = window.__nanoDataPolicyCfg;
    if (!cfg || (!cfg.ds && !(cfg.music && youtube))) return;
    if (node instanceof HTMLImageElement) {
      if (!node.loading) node.loading = 'lazy';
      node.decoding = 'async';
      if (cfg.ds && node.srcset) {
        const small = pickSmallestSrc(node.srcset);
        if (small && !node.getAttribute('src')) node.setAttribute('src', small);
        node.removeAttribute('srcset');
      }
      const curSrc = node.getAttribute('src') || '';
      if (youtube && /i\d*\.ytimg\.com\/vi\/[^/]+\/(maxresdefault|sddefault|hq720|hqdefault)\.(jpg|webp)/i.test(curSrc)) {
        node.setAttribute('src', curSrc.replace(/(maxresdefault|sddefault|hq720|hqdefault)\.(jpg|webp)/i, 'mqdefault.jpg'));
      }
    } else if (!cfg.ds) {
      return;
    } else if (node instanceof HTMLSourceElement && node.parentElement?.tagName === 'PICTURE') {
      if (node.srcset) {
        const small = pickSmallestSrc(node.srcset);
        if (small) node.srcset = small;
      }
    } else if (node instanceof HTMLIFrameElement) {
      if (!node.loading) node.loading = 'lazy';
    } else if (node instanceof HTMLVideoElement && node.paused) {
      if (!youtube || !node.closest('#movie_player,.html5-video-player')) {
        node.preload = 'none';
        if (node.muted || node.defaultMuted) node.removeAttribute('autoplay');
      }
    }
  }

  function inspect(root) {
    const cfg = window.__nanoDataPolicyCfg;
    if (!root || !cfg || (!cfg.ds && !(cfg.music && youtube))) return;
    prepare(root);
    root.querySelectorAll?.(cfg.ds ? 'img,picture > source,iframe,video' : 'img').forEach(prepare);
  }

  if (youtube) {
    const quality = 'small';
    const requested = new WeakMap();
    let pending = null;
    function applyQuality(video) {
      const cfg = window.__nanoDataPolicyCfg || {};
      if (!cfg.ds && !cfg.music) return;
      const player = video.closest('#movie_player,.html5-video-player');
      if (!player || !player.setPlaybackQualityRange) return;
      if (player.classList.contains('ad-showing') ||
          player.classList.contains('ad-interrupting')) return;
      try {
        const id = player.getVideoData?.()?.video_id || video.currentSrc || location.href;
        if (requested.get(player) === id) return;
        player.setPlaybackQualityRange(quality, quality);
        player.setPlaybackQuality?.(quality);
        requested.set(player, id);
      } catch (_) {}
    }
    function onMedia(e) {
      if (e.target instanceof HTMLVideoElement) applyQuality(e.target);
    }
    document.addEventListener('canplay', onMedia, true);
    document.addEventListener('playing', onMedia, true);
    document.addEventListener('yt-navigate-finish', () => {
      clearTimeout(pending);
      pending = setTimeout(() => {
        const video = document.querySelector('#movie_player video,.html5-video-player video');
        if (video) applyQuality(video);
        if (document.body) inspect(document.body);
      }, 300);
    });
    window.addEventListener('pagehide', () => clearTimeout(pending));
  }

  const observer = new MutationObserver(records => {
    const cfg = window.__nanoDataPolicyCfg;
    if (!cfg || (!cfg.ds && !(cfg.music && youtube))) return;
    for (const record of records) {
      for (const node of record.addedNodes) {
        if (node.nodeType === 1 && node.isConnected) inspect(node);
      }
    }
  });
  function watch() {
    const cfg = window.__nanoDataPolicyCfg;
    if (!document.body || !cfg || (!cfg.ds && !(cfg.music && youtube))) return;
    if (cfg.ds) stripSpeculativeLinks(document.head);
    inspect(document.body);
    observer.observe(document.body, { childList: true, subtree: true });
  }
  window.__nanoRefreshDataPolicy = () => {
    syncSaveDataFlag();
    const cfg = window.__nanoDataPolicyCfg;
    if (cfg && (cfg.ds || (cfg.music && youtube)) && document.body) watch();
    else observer.disconnect();
  };
  if (document.body) watch();
  else document.addEventListener('DOMContentLoaded', watch, { once: true });
  window.addEventListener('pagehide', () => observer.disconnect());
  window.addEventListener('pageshow', event => { if (event.persisted) watch(); });
})(
'''
      '$dataSaver, $audioOnlyMusic);';
}
