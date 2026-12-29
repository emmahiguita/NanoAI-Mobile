// browser_yt_audio_only_engine.dart — Motor 100% Solo Audio InnerTube para Modo Música en YouTube.
//
// QUÉ HACE:
// Cuando Modo Música está activo en `youtube.com` / `m.youtube.com`, solicita a `/youtubei/v1/player`
// un stream progresivo puro `audio/*` (Opus en Android, AAC MP4 en iOS) y sustituye `<video>.src`
// abandonando el flujo MSE/SABR de vídeo (`blob:`), reduciendo tráfico de red y decodificación GPU.
//
// CÓMO FUNCIONA:
// - Delega resolución de códecs, rotación de clientes y caché TTL en `browser_yt_audio_resolver.part.dart`.
// - Respeta ventana PiP (`data-nano-pip="1"`), aplica circuit-breaker (`reasserts < 3`), protege
//   carreras por secuencia (`engageSeq`), limpia timers en `pagehide` y restaura el stream MSE con vídeo
//   en el segundo actual cuando el usuario desactiva Modo Música.
//
// POR QUÉ EXISTE:
// Logra ahorro real de datos y menor carga térmica en YouTube WebView donde bloquear `mime=video` no basta (< 199 líneas).
library;

part 'browser_yt_audio_resolver.part.dart';

/// Genera el bloque JS idempotente `window.__nanoSyncAudioOnly(enabled)`.
abstract final class BrowserYtAudioOnlyEngine {
  const BrowserYtAudioOnlyEngine._();

  static const String script = '$_engineHead$_ytAudioResolverScript$_engineTail';

  static const String _engineHead = r'''
  (function() {
    if (window.__nanoSyncAudioOnly) return;
    let active = false, lastVid = '', inFlight = '', reasserts = 0, timer = null;
    let engageSeq = 0, hijacked = false, restoreTimer = null;
    const failedVids = new Set();

    const isEligibleHost = () => {
      const h = (location.hostname || '').toLowerCase();
      if (h === 'music.youtube.com') return false;
      return h === 'youtube.com' || h === 'www.youtube.com' || h === 'm.youtube.com';
    };

    function currentVideoId() {
      const p = document.querySelector('#movie_player, .html5-video-player');
      return p?.getVideoData?.()?.video_id || new URLSearchParams(location.search).get('v') || '';
    }
''';

  static const String _engineTail = r'''
    function applyPoster(v, vid) {
      if (!v) return;
      if (!vid) {
        v.style.removeProperty('background-image');
        v.style.removeProperty('background-size');
        v.style.removeProperty('background-position');
        v.style.removeProperty('background-repeat');
        return;
      }
      v.style.backgroundImage = 'url("https://i.ytimg.com/vi/' + vid + '/mqdefault.jpg")';
      v.style.backgroundSize = 'contain';
      v.style.backgroundPosition = 'center';
      v.style.backgroundRepeat = 'no-repeat';
    }

    async function engage(vid) {
      if (!active || !vid || !isEligibleHost() || inFlight === vid || failedVids.has(vid)) return;
      const p = document.querySelector('#movie_player, .html5-video-player');
      if (p && (p.classList.contains('ad-showing') || p.classList.contains('ad-interrupting'))) return;
      const v = p?.querySelector('video') || document.querySelector('video');
      if (!v || v.dataset?.nanoPip === '1' || document.pictureInPictureElement) return;
      if (v.src && !v.src.startsWith('blob:') && lastVid === vid) return;
      const seq = ++engageSeq;
      const allowOpus = supportsWebmOpus(v);
      inFlight = vid;
      const url = await resolveDirectAudio(vid, allowOpus);
      if (inFlight === vid) inFlight = '';
      if (!active || seq !== engageSeq || !url || currentVideoId() !== vid) return;
      if (v.dataset?.nanoPip === '1' || document.pictureInPictureElement) return;
      if (reasserts >= 3 && lastVid === vid) return;
      const snap = { t: v.currentTime || 0, r: v.playbackRate || 1, vol: v.volume, m: v.muted, paused: v.paused };
      lastVid = vid;
      reasserts++;
      const onMeta = () => {
        if (!active || seq !== engageSeq || currentVideoId() !== vid) return;
        try {
          if (snap.t > 1 && Number.isFinite(v.duration) && snap.t < v.duration - 1) v.currentTime = snap.t;
          v.playbackRate = snap.r;
          v.volume = snap.vol;
          v.muted = snap.m;
          if (!snap.paused) v.play().catch(() => {});
        } catch (_) {}
      };
      const onErr = () => {
        cache.delete(vid + (allowOpus ? ':opus' : ':aac') + (isUltraSave() ? ':ultra' : ':std'));
        failedVids.add(vid);
        hijacked = false;
        restoreVideoPlayback(v, true);
      };
      v.addEventListener('loadedmetadata', onMeta, { once: true });
      v.addEventListener('error', onErr, { once: true });
      try {
        window.flutter_inappwebview?.callHandler('nanoMusicAudioResolved', {
          videoId: vid, url: url, ext: allowOpus ? 'webm' : 'm4a',
        });
      } catch (_) {}
      applyPoster(v, vid);
      hijacked = true;
      v.src = url;
      v.load();
    }

    // Al desactivar Modo Música, limpia la portada estática y recupera el stream MSE con vídeo
    // desde el segundo actual para no dejar `<video>` atrapado en la pista solo-audio.
    function restoreVideoPlayback(v, wasHijacked) {
      applyPoster(v, '');
      if (!v || !isEligibleHost()) return;
      const hasDirectAudio = !!(v.src && !v.src.startsWith('blob:'));
      if (!hasDirectAudio && !wasHijacked) return;
      const vid = currentVideoId();
      if (!vid) return;
      const t = Number.isFinite(v.currentTime) ? Math.floor(v.currentTime) : 0;
      const wasPaused = v.paused;
      const p = document.querySelector('#movie_player, .html5-video-player');
      let restored = false;
      if (p) {
        try {
          if (wasPaused && typeof p.cueVideoById === 'function') {
            p.cueVideoById({ videoId: vid, startSeconds: t });
            restored = true;
          } else if (typeof p.loadVideoById === 'function') {
            p.loadVideoById({ videoId: vid, startSeconds: t });
            restored = true;
          }
        } catch (_) {}
      }
      const seq = engageSeq;
      restoreTimer = setTimeout(() => {
        restoreTimer = null;
        if (active || seq !== engageSeq || !isEligibleHost()) return;
        const cur = document.querySelector('#movie_player video, .html5-video-player video, video');
        const hasDirect = !!(cur && cur.src && !cur.src.startsWith('blob:'));
        // Con cueVideoById (pausado) YouTube deja src vacío hasta pulsar Play; solo recarga si sigue en solo-audio.
        const stillAudioOnly = wasPaused && restored
          ? hasDirect
          : (!cur || !cur.src || (hasDirect && cur.videoWidth === 0));
        if (!restored || stillAudioOnly) {
          try {
            const u = new URL(location.href);
            if (t > 2) u.searchParams.set('t', t + 's');
            location.replace(u.toString());
          } catch (_) {
            location.reload();
          }
        }
      }, restored ? 1200 : 120);
    }

    function schedule() {
      if (timer) clearTimeout(timer);
      if (!active || !isEligibleHost()) return;
      timer = setTimeout(() => {
        timer = null;
        const vid = currentVideoId();
        if (vid && vid !== lastVid) reasserts = 0;
        if (vid) engage(vid);
      }, 180);
    }

    // Re-engancha cuando <video> inicia reproducción (corrige carrera AT_DOCUMENT_START en datos lentos).
    const onMediaStart = (e) => {
      if (!active || !isEligibleHost() || !(e.target instanceof HTMLVideoElement)) return;
      if (e.target.src && !e.target.src.startsWith('blob:')) return;
      const vid = currentVideoId();
      if (vid && (vid !== lastVid || reasserts < 3)) schedule();
    };
    document.addEventListener('canplay', onMediaStart, true);
    document.addEventListener('playing', onMediaStart, true);
    window.addEventListener('yt-navigate-finish', () => { lastVid = ''; reasserts = 0; hijacked = false; schedule(); }, { passive: true });
    window.addEventListener('pagehide', () => {
      ++engageSeq;
      if (timer) { clearTimeout(timer); timer = null; }
      if (restoreTimer) { clearTimeout(restoreTimer); restoreTimer = null; }
    }, { passive: true });

    window.__nanoSyncAudioOnly = function(on) {
      active = !!on && isEligibleHost();
      if (restoreTimer) { clearTimeout(restoreTimer); restoreTimer = null; }
      if (!active) {
        ++engageSeq;
        if (timer) { clearTimeout(timer); timer = null; }
        const wasHijacked = hijacked;
        lastVid = ''; reasserts = 0; inFlight = ''; hijacked = false;
        const v = document.querySelector('#movie_player video, .html5-video-player video, video');
        restoreVideoPlayback(v, wasHijacked);
        return false;
      }
      schedule();
      return true;
    };
  })();
  ''';
}
