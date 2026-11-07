/// QUÉ HACE:
/// Inyecta un puente JavaScript en el DOM de cada página web cargada en InAppWebView.
///
/// PARA QUÉ SIRVE:
/// 1. Permite reproducir audio y video (YouTube, YouTube Music, podcasts, radio)
///    en segundo plano cuando el usuario navega a otras secciones de Nano AI o apaga la pantalla.
/// 2. Captura los metadatos reales del medio (título, artista, carátula, duración, posición)
///    y los envía a Flutter mediante `window.flutter_inappwebview.callHandler('audioState', ...)`.
/// 3. Conecta los controles de la barra de notificaciones del sistema Android
///    (`play`, `pause`, `seek`, `next`, `previous`) directamente con el reproductor HTML.
///
/// CÓMO FUNCIONA:
/// - Anula la `Page Visibility API`: engaña al sitio web reescribiendo los getters de
///   `document.hidden` (siempre false) y `document.visibilityState` (siempre 'visible').
/// - Detiene la propagación de eventos `visibilitychange` y `blur`, evitando pausas en segundo plano.
/// - Implementa `window.__nanoMediaBridge` para que Flutter ordene comandos de reproducción.
abstract final class BrowserMediaScript {
  static const sync = r'''
  (() => {
    // Evita inyecciones duplicadas si el script ya fue inicializado en este documento.
    if (window.__nanoMediaBridge) return;

    // Falsificación universal de la Page Visibility API y Document Focus:
    // Engaña a YouTube y reproductores web para que crean que la pestaña siempre está activa y visible.
    try {
      Object.defineProperty(Document.prototype, 'hidden', { get: () => false, configurable: true });
      Object.defineProperty(Document.prototype, 'visibilityState', { get: () => 'visible', configurable: true });
      Object.defineProperty(Document.prototype, 'webkitVisibilityState', { get: () => 'visible', configurable: true });
      Object.defineProperty(document, 'hidden', { get: () => false, configurable: true });
      Object.defineProperty(document, 'visibilityState', { get: () => 'visible', configurable: true });
      Object.defineProperty(document, 'webkitVisibilityState', { get: () => 'visible', configurable: true });
      Document.prototype.hasFocus = () => true;
      document.hasFocus = () => true;
    } catch (_) {}

    // Cancela en fase de captura cualquier evento que notifique pérdida de foco o cambio a segundo plano.
    const stopVis = e => e.stopImmediatePropagation();
    for (const type of ['visibilitychange', 'webkitvisibilitychange', 'pagehide']) {
      window.addEventListener(type, stopVis, true);
      document.addEventListener(type, stopVis, true);
    }
    window.addEventListener('blur', stopVis, true);

    let current = null, lastUpdate = 0;
    const ids = new WeakMap();
    let nextId = 0;

    // Localiza botones de navegación de pistas en reproductores web (YouTube mobile y desktop).
    const button = action => {
      const p = document.querySelector('.html5-video-player, #movie_player');
      if (action === 'next' && p && p.nextVideo) {
        return { click: () => { try { p.nextVideo(); } catch (_) {} } };
      }
      if (action === 'previous' && p && p.previousVideo) {
        return { click: () => { try { p.previousVideo(); } catch (_) {} } };
      }
      const sel = action === 'next'
        ? '.ytp-next-button, .ytm-next-button, [aria-label*="Next"], [aria-label*="Siguiente"]'
        : '.ytp-prev-button, .ytm-prev-button, [aria-label*="Previous"], [aria-label*="Anterior"]';
      return Array.from(document.querySelectorAll(sel)).find(b =>
        !b.disabled && b.getAttribute('aria-disabled') !== 'true' && b.getClientRects().length
      );
    };

    // Encuentra el elemento <video> o <audio> que está reproduciéndose activamente.
    function selected() {
      const all = Array.from(document.querySelectorAll('video,audio'));
      return all.find(m => !m.paused && !m.ended && !m.muted)
        || (current?.isConnected ? current : null);
    }

    // Informa el estado y metadatos del medio a la capa Flutter / Android.
    function report() {
      // Durante un anuncio el skipper cambia velocidad y posición; reportarlo
      // mostraba "16x / cargando" en la notificación y llenaba el canal JS.
      const yp = document.querySelector('.html5-video-player, #movie_player');
      if (yp && yp.classList.contains('ad-showing')) return;
      const m = selected();
      current = m;
      if (!window.flutter_inappwebview?.callHandler) return;
      const metadata = navigator.mediaSession?.metadata;
      if (m && !ids.has(m)) ids.set(m, ++nextId);
      const rawTitle = metadata?.title || document.title || '';
      const cleanTitle = rawTitle.replace(/\s*-\s*YouTube.*$/i, '').trim();

      window.flutter_inappwebview.callHandler('audioState', {
        present: !!m,
        ended: !!m?.ended,
        mediaId: m ? ids.get(m) : '',
        playing: !!m && !m.paused && !m.ended,
        buffering: !!m && m.readyState < 3,
        title: cleanTitle.length > 0 ? cleanTitle : (rawTitle.length > 0 ? rawTitle : 'Audio de Nano'),
        artist: metadata?.artist || location.hostname.replace(/^www\./, ''),
        artwork: metadata?.artwork?.[0]?.src || null,
        duration: Number.isFinite(m?.duration) ? m.duration : 0,
        position: Number.isFinite(m?.currentTime) ? m.currentTime : 0,
        speed: m?.playbackRate || 1,
        next: !!button('next'),
        previous: !!button('previous')
      }).catch(() => {});
    }

    // Ejecuta comandos enviados desde la notificación multimedia o la UI nativa.
    async function command(action, position) {
      const m = selected();
      if (!m) { report(); return false; }
      try {
        const p = document.querySelector('.html5-video-player, #movie_player');
        if (action === 'play') {
          if (p && p.playVideo) p.playVideo();
          else await m.play();
        } else if (action === 'pause') {
          if (p && p.pauseVideo) p.pauseVideo();
          else m.pause();
        } else if (action === 'seek' && Number.isFinite(m.duration)) {
          if (p && p.seekTo) p.seekTo(position, true);
          else m.currentTime = Math.max(0, Math.min(position, m.duration));
        } else if (action === 'next' || action === 'previous') {
          button(action)?.click();
        }
        report();
        return true;
      } catch (_) { report(); return false; }
    }

    // Registra los handlers estándar de la MediaSession API del navegador.
    if (navigator.mediaSession) {
      try {
        navigator.mediaSession.setActionHandler('play', () => command('play'));
        navigator.mediaSession.setActionHandler('pause', () => command('pause'));
        navigator.mediaSession.setActionHandler('seekto', d => command('seek', d.seekTime));
        navigator.mediaSession.setActionHandler('previoustrack', () => command('previous'));
        navigator.mediaSession.setActionHandler('nexttrack', () => command('next'));
      } catch (_) {}
    }

    // Expone el puente global para evaluación desde Flutter InAppWebViewController.
    window.__nanoMediaBridge = {command, report};

    // Escucha eventos de medios nativos para reportar cambios inmediatamente.
    const events = ['play', 'playing', 'pause', 'ended', 'emptied', 'waiting',
      'loadedmetadata', 'durationchange', 'seeked', 'ratechange', 'volumechange'];
    for (const event of events) document.addEventListener(event, e => {
      if (!(e.target instanceof HTMLMediaElement)) return;
      if (event === 'play') current = e.target;
      report();
    }, true);

    // Muestreo periódico de la posición de reproducción cada 5 segundos.
    document.addEventListener('timeupdate', () => {
      if (Date.now() - lastUpdate < 5000) return;
      lastUpdate = Date.now();
      report();
    }, true);

    window.addEventListener('flutterInAppWebViewPlatformReady', report);
    document.addEventListener('DOMContentLoaded', report, {once:true});
    report();
  })();
  ''';
}
