/// Puente JavaScript inyectado en InAppWebView para sincronizar audio en segundo
/// plano, capturar metadatos reales y respetar pausas deliberadas del usuario.
abstract final class BrowserMediaScript {
  static const sync = r'''
  (() => {
    if (window.__nanoMediaBridge) return;

    try {
      for (const target of [Document.prototype, document]) {
        Object.defineProperty(target, 'hidden', { get: () => false, configurable: true });
        Object.defineProperty(target, 'visibilityState', { get: () => 'visible', configurable: true });
        Object.defineProperty(target, 'webkitVisibilityState', { get: () => 'visible', configurable: true });
        target.hasFocus = () => true;
      }
    } catch (_) {}

    let bgTransitionUntil = 0, userPaused = false;
    const bgTimers = [];
    const clearBgTimers = () => { while (bgTimers.length) clearTimeout(bgTimers.pop()); };
    const markBgTransition = () => { bgTransitionUntil = Date.now() + 1800; };
    const stopVis = e => { markBgTransition(); e.stopImmediatePropagation(); };
    for (const type of ['visibilitychange', 'webkitvisibilitychange', 'pagehide']) {
      window.addEventListener(type, stopVis, true);
      document.addEventListener(type, stopVis, true);
    }
    window.addEventListener('blur', stopVis, true);
    window.addEventListener('focus', () => { bgTransitionUntil = 0; }, true);
    window.addEventListener('pageshow', () => { bgTransitionUntil = 0; }, true);

    let current = null, lastUpdate = 0;
    const ids = new WeakMap();
    let nextId = 0;

    const siteHandlers = {};
    const origSetAction = navigator.mediaSession?.setActionHandler?.bind(navigator.mediaSession);
    if (origSetAction) {
      try {
        navigator.mediaSession.setActionHandler = (type, fn) => {
          if (!fn?.__nanoOwn) siteHandlers[type] = fn;
          try { origSetAction(type, fn); } catch (_) {}
        };
      } catch (_) {}
    }

    const button = action => {
      const p = document.querySelector('.html5-video-player, #movie_player');
      if (action === 'next' && p && p.nextVideo) return { click: () => { try { p.nextVideo(); } catch (_) {} } };
      if (action === 'previous' && p && p.previousVideo) return { click: () => { try { p.previousVideo(); } catch (_) {} } };
      const sel = action === 'next'
        ? '.ytp-next-button, .ytm-next-button, [aria-label*="Next"], [aria-label*="Siguiente"]'
        : '.ytp-prev-button, .ytm-prev-button, [aria-label*="Previous"], [aria-label*="Anterior"]';
      return Array.from(document.querySelectorAll(sel)).find(b =>
        !b.disabled && b.getAttribute('aria-disabled') !== 'true' && b.getClientRects().length
      );
    };

    function selected() {
      const all = Array.from(document.querySelectorAll('video,audio'));
      return all.find(m => !m.paused && !m.ended && !m.muted)
        || (current?.isConnected ? current : all[0] || null);
    }

    function report() {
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

    async function command(action, position) {
      const m = selected();
      if (!m) { report(); return false; }
      try {
        const p = document.querySelector('.html5-video-player, #movie_player');
        if (action === 'play') {
          userPaused = false;
          clearBgTimers();
          if (typeof siteHandlers.play === 'function') try { siteHandlers.play({ action: 'play' }); } catch (_) {}
          if (p && typeof p.playVideo === 'function') p.playVideo();
          else await m.play().catch(() => {});
        } else if (action === 'pause') {
          userPaused = true;
          bgTransitionUntil = 0;
          clearBgTimers();
          if (typeof siteHandlers.pause === 'function') try { siteHandlers.pause({ action: 'pause' }); } catch (_) {}
          if (p && typeof p.pauseVideo === 'function') try { p.pauseVideo(); } catch (_) {}
          const btn = document.querySelector('.ytp-play-button[aria-label*="Pause"], .ytp-play-button[aria-label*="Pausa"], [aria-label*="Pause"], [aria-label*="Pausar"], [aria-label*="Pausa"], button[data-id="play-pause"]');
          if (btn && !btn.disabled) try { btn.click(); } catch (_) {}
          for (const el of document.querySelectorAll('video,audio')) {
            if (!el.paused) try { el.pause(); } catch (_) {}
          }
        } else if (action === 'seek' && Number.isFinite(m.duration)) {
          if (p && p.seekTo) p.seekTo(position, true);
          else m.currentTime = Math.max(0, Math.min(position, m.duration));
        } else if (action === 'next' || action === 'previous') {
          button(action)?.click();
        } else if (action === 'pip') {
          const v = (m && m.tagName === 'VIDEO') ? m : document.querySelector('video');
          if (!v) return false;
          v.removeAttribute('disablepictureinpicture');
          if (v.webkitSupportsPresentationMode && v.webkitSetPresentationMode) {
            const next = v.webkitPresentationMode === 'picture-in-picture' ? 'inline' : 'picture-in-picture';
            v.webkitSetPresentationMode(next);
            return true;
          }
          if (document.pictureInPictureElement) { await document.exitPictureInPicture(); return true; }
          if (v.requestPictureInPicture) { await v.requestPictureInPicture(); return true; }
          return false;
        }
        report();
        return true;
      } catch (_) { report(); return false; }
    }

    if (origSetAction) {
      try {
        const reg = (type, fn) => { fn.__nanoOwn = true; origSetAction(type, fn); };
        reg('play', () => command('play'));
        reg('pause', () => command('pause'));
        reg('seekto', d => command('seek', d.seekTime));
        reg('previoustrack', () => command('previous'));
        reg('nexttrack', () => command('next'));
      } catch (_) {}
    }

    function ensureBackgroundPlay() {
      const m = selected();
      if (!m || userPaused || m.ended) return false;
      markBgTransition();
      clearBgTimers();
      for (const delay of [120, 420, 900]) {
        bgTimers.push(setTimeout(() => {
          if (!userPaused && m.paused && !m.ended) m.play().catch(() => {});
        }, delay));
      }
      return true;
    }

    window.__nanoMediaBridge = {command, report, ensureBackgroundPlay};

    const events = ['play', 'playing', 'pause', 'ended', 'emptied', 'waiting',
      'loadedmetadata', 'durationchange', 'seeked', 'ratechange', 'volumechange'];
    for (const event of events) document.addEventListener(event, e => {
      if (!(e.target instanceof HTMLMediaElement)) return;
      const media = e.target;
      if (media.tagName === 'VIDEO') {
        media.removeAttribute('disablepictureinpicture');
        media.playsInline = true;
      }
      if (event === 'play' || event === 'playing') {
        userPaused = false;
        current = media;
      } else if (event === 'pause') {
        if (Date.now() <= bgTransitionUntil && !userPaused && !media.ended) {
          ensureBackgroundPlay();
        } else {
          userPaused = true;
          clearBgTimers();
        }
      }
      report();
    }, true);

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
