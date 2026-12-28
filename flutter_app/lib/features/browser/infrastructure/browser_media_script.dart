// browser_media_script.dart — Puente JS de audio continuo en segundo plano y MediaSession inteligente.
//
// QUÉ HACE:
// Expone `window.__nanoMediaBridge` (`command`, `report`, `markBackground`, `ensureBackgroundPlay`,
// `nextRandom`, `prevTrack`, `autoAdvanceIfEnded`) y sincroniza el `<audio>`/`<video>` real con
// `BrowserAudioHandler`.
//
// CÓMO FUNCIONA:
// - Aísla `visibilitychange`/`blur`, resuelve metadatos reales del reproductor YouTube (evitando
//   títulos genéricos `"YouTube"`) y mantiene activos `next`/`previous` aunque el HUD se oculte.
// - `command('next' | 'previous')` combina el reproductor con la cola `musicaTE`
//   (`nextRandom` / `prevTrack`); las semillas de búsqueda viven en `_mediaSeedScript`.
// POR QUÉ EXISTE:
// Garantiza audio 100 % continuo en segundo plano y pantalla apagada sin ventana PiP (< 200 líneas).
library;

part 'browser_media_script_bandit.part.dart';
part 'browser_media_script_candidates.part.dart';
part 'browser_media_script_taste.part.dart';
part 'browser_media_script_fresh.part.dart';
part 'browser_media_script_seed.part.dart';
part 'browser_media_script_shelf.part.dart';
part 'browser_media_script_queue.part.dart';
part 'browser_media_script_events.part.dart';
part 'browser_media_script_sabr_guard.part.dart';

/// Generador del script JS inyectado en el WebView para audio continuo y cola inteligente.
abstract final class BrowserMediaScript {
  static const String sync =
      '$_core\n$_mediaBanditScript\n$_mediaCandidatesScript\n$_mediaTasteScript\n$_mediaFreshScript\n$_mediaSeedScript\n$_mediaShelfScript\n$_mediaQueueScript\n$_mediaEventsScript\n$_mediaSabrGuardScript';

  static const String _core = r'''
  (() => {
    if (window.__nanoMediaBridge) return;

    try {
      const nativeHidden = Object.getOwnPropertyDescriptor(Document.prototype, 'hidden')?.get;
      if (nativeHidden) window.__nanoNativeHidden = () => { try { return !!nativeHidden.call(document); } catch (_) { return false; } };
      for (const target of [Document.prototype, document]) {
        Object.defineProperty(target, 'hidden', { get: () => false, configurable: true });
        Object.defineProperty(target, 'visibilityState', { get: () => 'visible', configurable: true });
        Object.defineProperty(target, 'webkitVisibilityState', { get: () => 'visible', configurable: true });
        target.hasFocus = () => true;
      }
    } catch (_) {}

    let bgTransitionUntil = 0, lastBgEventAt = 0, userPaused = false, userMuted = false, lastUserInputAt = 0, bgRetries = 0, wasPlayingBeforeBg = false, userAllowedPlay = false;
    const bgTimers = [], clearBgTimers = () => { while (bgTimers.length) clearTimeout(bgTimers.pop()); };
    const markBackground = (ms = 4500) => {
      const m = selected(), live = !!(m && !m.paused && !m.ended && !m.muted);
      if (live) { wasPlayingBeforeBg = true; bgTransitionUntil = Date.now() + ms; bgRetries = 0; }
    };
    const stopVis = e => {
      const m = selected(), live = !!(m && !m.paused && !m.ended && !m.muted);
      wasPlayingBeforeBg = live;
      if (live) { lastBgEventAt = Date.now(); bgTransitionUntil = Date.now() + 4500; bgRetries = 0; }
      if (e.type === 'visibilitychange') try { window.dispatchEvent(new Event('nano:visibilitychange')); } catch (_) {}
      if (e.type !== 'pagehide') e.stopImmediatePropagation();
    };
    for (const type of ['visibilitychange', 'webkitvisibilitychange', 'pagehide']) {
      window.addEventListener(type, stopVis, true); document.addEventListener(type, stopVis, true);
    }
    for (const t of ['pointerdown', 'touchstart', 'keydown']) {
      window.addEventListener(t, e => { if (e.isTrusted) lastUserInputAt = Date.now(); }, { capture: true, passive: true });
    }
    window.addEventListener('blur', stopVis, true);
    const resetBg = () => { bgTransitionUntil = 0; lastBgEventAt = 0; bgRetries = 0; };
    window.addEventListener('focus', resetBg, true); window.addEventListener('pageshow', resetBg, true);

    let current = null, lastUpdate = 0, nextId = 0;
    const ids = new WeakMap(), siteHandlers = {};
    const origSetAction = navigator.mediaSession?.setActionHandler?.bind(navigator.mediaSession);
    if (origSetAction) {
      try {
        navigator.mediaSession.setActionHandler = (type, fn) => {
          if (!fn?.__nanoOwn) siteHandlers[type] = fn;
          try { origSetAction(type, fn); } catch (_) {}
        };
      } catch (_) {}
    }

    const ytPlayer = () => document.querySelector('#movie_player, .html5-video-player');
    const isAdPlaying = () => {
      const p = ytPlayer();
      return !!(p && (p.classList.contains('ad-showing') || p.classList.contains('ad-interrupting')));
    };

    const button = action => {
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
        || (current?.isConnected && (!current.muted || !isAdPlaying()) ? current : null)
        || all.find(m => !m.muted && (m.readyState >= 1 || !!m.currentSrc))
        || all.find(m => m.closest('#movie_player,ytm-player,.html5-video-player') && (m.readyState >= 1 || !!m.currentSrc))
        || null;
    }

    function selectedVideo() {
      const vids = Array.from(document.querySelectorAll('video'));
      return vids.find(v => !v.paused && !v.ended && !v.muted)
        || vids.find(v => !v.paused && !v.ended)
        || (current?.tagName === 'VIDEO' && current.isConnected ? current : null)
        || vids.find(v => v.readyState >= 1 || !!v.currentSrc) || null;
    }

    function resolveTrackMeta(yp, metadata) {
      const vd = yp?.getVideoData?.() || {};
      const domTitle = document.querySelector('.slim-video-information-title, ytd-watch-metadata h1, h2.slim-video-information-title')?.textContent?.trim() || '';
      const rawTitle = metadata?.title || vd.title || domTitle || document.title || '';
      const clean = rawTitle.replace(/^\(\d+\)\s*/, '').replace(/\s*-\s*YouTube.*$/i, '').trim();
      const title = (clean && clean.toLowerCase() !== 'youtube') ? clean : (vd.title || domTitle || clean || 'Audio de Nano');
      const artist = metadata?.artist || vd.author || location.hostname.replace(/^(m|www)\./, '');
      const vid = vd.video_id || new URLSearchParams(location.search).get('v') || '';
      const ytThumb = /^[a-zA-Z0-9_-]{6,20}$/.test(vid) ? ('https://i.ytimg.com/vi/' + vid + '/hqdefault.jpg') : null;
      const ogThumb = document.querySelector('meta[property="og:image"]')?.content || null;
      return { title, artist, thumb: metadata?.artwork?.[0]?.src || ytThumb || ogThumb };
    }

    function report() {
      if (isAdPlaying() || !window.flutter_inappwebview?.callHandler) return;
      const yp = ytPlayer();
      const m = selected();
      current = m;
      if (m && !ids.has(m)) ids.set(m, ++nextId);
      const meta = resolveTrackMeta(yp, navigator.mediaSession?.metadata);
      const canNext = !!(button('next') || hasWatchCandidates() || yp?.nextVideo);
      const canPrev = !!(m && ((m.currentTime || 0) > 3.5 || hasHistoryTrack() || history.length > 1 || button('previous')));
      window.flutter_inappwebview.callHandler('audioState', {
        present: !!m,
        ended: !!m?.ended,
        mediaId: m ? ids.get(m) : '',
        playing: !!m && !m.paused && !m.ended && (!m.muted || !userMuted),
        buffering: !!m && m.readyState < 3 && !m.paused,
        title: meta.title,
        artist: meta.artist,
        artwork: meta.thumb || m?.poster || null,
        duration: Number.isFinite(m?.duration) ? m.duration : 0,
        position: Number.isFinite(m?.currentTime) ? m.currentTime : 0,
        speed: m?.playbackRate || 1,
        next: canNext,
        previous: canPrev
      }).catch(() => {});
    }

    async function command(action, position) {
      const m = selected() || selectedVideo();
      if (!m && action !== 'next' && action !== 'previous') { report(); return false; }
      try {
        const p = ytPlayer();
        if (action === 'play') {
          userPaused = false; userMuted = false; userAllowedPlay = true; bgRetries = 0; clearBgTimers();
          if (typeof siteHandlers.play === 'function') try { siteHandlers.play({ action: 'play' }); } catch (_) {}
          attemptUnmuteAndPlay(m);
        } else if (action === 'pause') {
          userPaused = true; bgTransitionUntil = 0; bgRetries = 4; clearAutoPlay(); clearBgTimers();
          if (typeof siteHandlers.pause === 'function') try { siteHandlers.pause({ action: 'pause' }); } catch (_) {}
          if (p && typeof p.pauseVideo === 'function') try { p.pauseVideo(); } catch (_) {}
          for (const el of document.querySelectorAll('video,audio')) {
            if (!el.paused) try { el.pause(); } catch (_) {}
          }
        } else if (action === 'seek' && m && Number.isFinite(m.duration)) {
          if (p && p.seekTo) p.seekTo(position, true);
          else m.currentTime = Math.max(0, Math.min(position, m.duration));
        } else if (action === 'next') {
          userPaused = false; bgRetries = 0; armAutoPlay(12000);
          const listId = new URLSearchParams(location.search).get('list') || '';
          // Respeta playlists/álbumes explícitos del usuario (PL, OLAK, UU, LL, WL),
          // pero escapa de los Mixes automáticos `list=RD` de YouTube que repiten ~25 pistas.
          const isUserPlaylist = !!listId && !listId.startsWith('RD');
          const beforeHref = location.href;
          if (isUserPlaylist && p && typeof p.nextVideo === 'function') {
            try { p.nextVideo(); } catch (_) {}
            setTimeout(() => { if (!userPaused && location.href === beforeHref) nextRandom(); }, 380);
          } else if (!nextRandom() && p && typeof p.nextVideo === 'function') {
            try { p.nextVideo(); } catch (_) {}
          }
        } else if (action === 'previous') {
          userPaused = false; bgRetries = 0;
          if (m && Number.isFinite(m.currentTime) && m.currentTime > 4) {
            if (p && p.seekTo) p.seekTo(0, true); else m.currentTime = 0;
            attemptUnmuteAndPlay(m);
          } else {
            prevTrack();
          }
        }
        report();
        return true;
      } catch (_) { report(); return false; }
    }
  ''';
}
