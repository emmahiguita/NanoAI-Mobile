// browser_media_script_events.part.dart — Listeners multimedia, escape de Mix RD y estantería fresca.
//
// QUÉ HACE:
// - Registra handlers de `navigator.mediaSession` y eventos reales de `HTMLMediaElement`.
// - Intercepta botón Siguiente táctil (`pointerup`/`click`) y limpia enlaces `&list=RD*` al tocar.
// - Dispara `scheduleFreshDiscovery()` al navegar y reproducir sin cancelar timers en `pause` automático.
//
// POR QUÉ EXISTE:
// Mantiene reproducción fluida y variedad visual/auditiva continua (< 199 líneas físicas).

part of 'browser_media_script.dart';

const String _mediaEventsScript = r'''
    let lastPlayAttemptAt = 0;
    function attemptUnmuteAndPlay(target) {
      if (!target || userPaused || target.ended || isAdPlaying()) return;
      const now = Date.now();
      if (now - lastPlayAttemptAt < 320) return;
      lastPlayAttemptAt = now;
      const p = ytPlayer();
      if (!userMuted && target.muted) {
        try { target.muted = false; } catch (_) {}
        try { if (p && typeof p.unMute === 'function') p.unMute(); } catch (_) {}
      }
      if (p && typeof p.playVideo === 'function') { try { p.playVideo(); } catch (_) {} }
      if (target.paused) {
        const pr = target.play?.();
        if (pr && typeof pr.catch === 'function') pr.catch(() => { report(); });
      }
    }

    function ensureBackgroundPlay() {
      if (userPaused || isAdPlaying()) return false;
      const m = selected() || selectedVideo();
      if (!m || m.ended || bgRetries >= 4) return false;
      if (!m.paused && (!m.muted || userMuted)) { markBackground(4500); return true; }
      clearBgTimers();
      for (const delay of [140, 520, 1150, 2100]) {
        bgTimers.push(setTimeout(() => {
          const target = selected() || selectedVideo() || m;
          if (!target || userPaused || target.ended || isAdPlaying() || bgRetries >= 4) return;
          if (!target.paused && (!target.muted || userMuted)) { report(); return; }
          bgRetries++;
          attemptUnmuteAndPlay(target);
          if (bgRetries >= 4) report();
        }, delay));
      }
      return true;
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

    let lastNavAt = 0, lastKnownHref = location.href;
    const markNav = () => {
      lastNavAt = Date.now();
      lastKnownHref = location.href;
      bgRetries = 0;
      if (Date.now() <= bgTransitionUntil) markBackground(5500);
      scheduleFreshDiscovery(650);
    };
    for (const navEv of ['yt-navigate-start', 'yt-navigate-finish', 'popstate']) {
      window.addEventListener(navEv, markNav, { passive: true });
    }

    const isUserPlaylistUrl = () => {
      const l = new URLSearchParams(location.search).get('list') || '';
      return !!l && !l.startsWith('RD');
    };

    let lastNextInterceptAt = 0;
    const interceptNextControl = e => {
      if (!e.isTrusted || isUserPlaylistUrl()) return;
      const btn = e.target?.closest?.('.ytp-next-button, .ytm-next-button, [aria-label*="Siguiente"], [aria-label*="Next"]');
      if (!btn || !hasWatchCandidates()) return;
      e.preventDefault(); e.stopImmediatePropagation();
      const now = Date.now();
      if (now - lastNextInterceptAt < 450) return;
      lastNextInterceptAt = now;
      nextRandom(true);
    };
    document.addEventListener('pointerup', interceptNextControl, true);
    document.addEventListener('click', e => {
      interceptNextControl(e);
      if (e.defaultPrevented || !e.isTrusted) return;
      const link = e.target?.closest?.('a[href*="watch?v="]');
      if (!link || link.closest('#__nano-fresh-music-shelf')) return;
      try {
        const u = new URL(link.href, location.href);
        if ((u.searchParams.get('list') || '').startsWith('RD') && u.searchParams.get('v')) {
          u.searchParams.delete('list'); u.searchParams.delete('index'); u.searchParams.delete('start_radio');
          link.href = u.pathname + u.search;
        }
      } catch (_) {}
    }, true);

    window.__nanoMediaBridge = {
      command, report, markBackground,
      ensureBackgroundPlay, nextRandom, prevTrack, autoAdvanceIfEnded,
      getTasteSnapshot, activateDiscoveryChip, fetchFreshMusicBatch, setFreshFilterMode,
      setRadioMode, getRadioMode, blockCurrentTrack, blockCurrentArtist
    };

    const events = ['play','playing','pause','ended','emptied','waiting','loadedmetadata','canplay','durationchange','seeked','ratechange','volumechange'];
    for (const event of events) document.addEventListener(event, e => {
      if (!(e.target instanceof HTMLMediaElement)) return;
      const media = e.target;
      if (media.tagName === 'VIDEO') media.playsInline = true;
      if (isAdPlaying()) return;

      if (event === 'playing') {
        userPaused = false; bgRetries = 0; clearAutoNext();
        if (media.currentTime > 0.12) clearAutoPlay();
        if (!userMuted && media.muted) attemptUnmuteAndPlay(media);
        current = media; rememberCurrent();
        scheduleFreshDiscovery(900);
      } else if (event === 'play') {
        userPaused = false; bgRetries = 0; clearAutoNext();
        current = media; rememberCurrent();
      } else if ((event === 'loadedmetadata' || event === 'canplay') && !userPaused && (isAutoPlayActive() || Date.now() <= bgTransitionUntil)) {
        if (media.paused || (!userMuted && media.muted)) attemptUnmuteAndPlay(media);
      } else if (event === 'ended' && !userPaused) {
        const endedHref = location.href;
        clearAutoNext();
        if (!isUserPlaylistUrl()) {
          if (preEndHandoffId !== extractVideoId(endedHref)) nextRandom(false);
        } else {
          autoNextTimer = setTimeout(() => {
            autoNextTimer = null;
            if (userPaused || isAdPlaying() || location.href !== endedHref) return;
            const active = selected();
            if (!active || active.ended || active.paused) nextRandom(false);
          }, 950);
        }
      } else if (event === 'pause') {
        const navTransition = location.href !== lastKnownHref || (Date.now() - lastNavAt) <= 3200;
        lastKnownHref = location.href;
        const inBgTransition = Date.now() <= bgTransitionUntil || (Date.now() - lastBgEventAt) <= 3500;
        const userInitiated = !navTransition && !inBgTransition && (Date.now() - lastUserInputAt) <= 950;
        const involuntaryYtPause = !userInitiated && !userPaused && !media.ended &&
          media.currentTime > 0.5 && /(^|\.)youtube\.com$/i.test(location.hostname);
        if (userInitiated) {
          userPaused = true; clearAutoNext(); clearAutoPlay(); clearBgTimers();
        } else if (!userPaused && !media.ended && (inBgTransition || isAutoPlayActive() || navTransition || involuntaryYtPause)) {
          if (involuntaryYtPause) {
            const confirmBtn = document.querySelector('yt-confirm-dialog-renderer #confirm-button button, yt-confirm-dialog-renderer #confirm-button');
            if (confirmBtn && confirmBtn.getClientRects().length) { try { confirmBtn.click(); } catch (_) {} }
          }
          if (navTransition || involuntaryYtPause) bgRetries = 0;
          ensureBackgroundPlay();
          return;
        } else {
          clearBgTimers();
        }
      }
      report();
    }, true);

    let learnedVideoId = '', preEndHandoffId = '';
    document.addEventListener('timeupdate', () => {
      const m = selected();
      const vid = extractVideoId(location.href);
      if (m && vid && !userPaused && !m.paused && !isAdPlaying() && !isUserPlaylistUrl()) {
        const dur = Number.isFinite(m.duration) ? m.duration : 0;
        const pos = Number.isFinite(m.currentTime) ? m.currentTime : 0;
        if (dur > 25 && (dur - pos) <= 1.2 && preEndHandoffId !== vid) {
          preEndHandoffId = vid; nextRandom(false); return;
        }
        if (vid !== learnedVideoId && (pos >= 35 || (dur > 25 && pos / dur >= 0.45))) {
          learnedVideoId = vid; rememberTrackPlay(vid);
          const meta = resolveTrackMeta(ytPlayer(), navigator.mediaSession?.metadata);
          rememberAuthor(meta.artist); recordTrackFeedback(meta, pos, dur, false);
        }
      }
      if (Date.now() - lastUpdate < 5000) return;
      lastUpdate = Date.now(); report();
    }, true);

    window.addEventListener('flutterInAppWebViewPlatformReady', () => { report(); scheduleFreshDiscovery(500); });
    document.addEventListener('DOMContentLoaded', () => {
      if (!userPaused && isAutoPlayActive()) ensureBackgroundPlay();
      report(); scheduleFreshDiscovery(750);
    }, { once: true });
    report();
    scheduleFreshDiscovery(1100);
  })();
  ''';
