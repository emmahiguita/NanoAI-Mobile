/// Reduce la precarga de medios y solicita baja resolución al reproductor.
abstract final class BrowserDataSaverScript {
  static const String scriptGroup = 'nano_data_saver';

  /// Genera una política por documento sin alterar streams ni búferes del sitio.
  static String build({
    required bool dataSaver,
    required bool audioOnlyMusic,
  }) =>
      '(function(ds, music) {'
      r'''
  if (window.__nanoDataPolicyInstalled) return;
  window.__nanoDataPolicyInstalled = true;
  const youtube = /(^|\.)youtube(-nocookie)?\.com$/.test(location.hostname);
  if (ds) {
    try {
      if (navigator.connection) {
        Object.defineProperty(navigator.connection, 'saveData', {
          get: () => true, configurable: true
        });
      }
    } catch (_) {}
  }

  if (youtube) {
    const quality = music ? 'tiny' : 'small';
    const requested = new WeakMap();
    let pending = null;
    function applyQuality(video) {
      const player = video.closest('#movie_player,.html5-video-player');
      if (!player || !player.setPlaybackQualityRange) return;
      if (player.classList.contains('ad-showing') ||
          player.classList.contains('ad-interrupting')) return;
      try {
        const id = player.getVideoData?.()?.video_id || video.currentSrc || location.href;
        if (requested.get(player) === id) return;
        const target = window.__nanoThermalCfg?.eco ? 'tiny' : quality;
        player.setPlaybackQualityRange(target, target);
        player.setPlaybackQuality?.(target);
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
      }, 300);
    });
    window.addEventListener('pagehide', () => clearTimeout(pending));
    return;
  }

  if (!ds) return;
  function prepare(node) {
    if (node instanceof HTMLVideoElement && node.paused) {
      node.preload = 'none';
      if (node.muted || node.defaultMuted) node.removeAttribute('autoplay');
    }
  }
  function inspect(root) {
    prepare(root);
    root.querySelectorAll('video').forEach(prepare);
  }
  const observer = new MutationObserver(records => {
    for (const record of records) {
      for (const node of record.addedNodes) {
        if (node.nodeType === 1 && node.isConnected) inspect(node);
      }
    }
  });
  function watch() {
    if (!document.body) return;
    inspect(document.body);
    observer.observe(document.body, {childList: true, subtree: true});
  }
  if (document.body) watch();
  else document.addEventListener('DOMContentLoaded', watch, {once: true});
  window.addEventListener('pagehide', () => observer.disconnect());
  window.addEventListener('pageshow', event => { if (event.persisted) watch(); });
})(
'''
      '$dataSaver, $audioOnlyMusic);';
}
