import 'browser_yt_audio_only_engine.dart';

/// QUÉ HACE:
/// Inyecta y conmuta en caliente el "Modo Música" dentro de páginas de YouTube
/// (`m.youtube.com`, `www.youtube.com`, `music.youtube.com`) sin recargar la
/// pestaña ni interrumpir la pista de audio en curso.
///
/// CÓMO FUNCIONA:
/// - Expone `window.__nanoSetYouTubeMusicMode(enabled)` de forma idempotente.
/// - Aplica una `CSSStyleSheet` adoptada (compatible con Trusted Types, con respaldo
///   `<style>`) que oculta estantes de Shorts, banners promocionales, mercancía y
///   previsualizaciones animadas pesadas, manteniendo intactos el reproductor, el
///   scroll nativo a 90/120 Hz y la cuadrícula de música.
/// - Solicita calidad `'small'` (240p) para conservar audio DASH Opus de 128–160 kbps
///   reduciendo carga de GPU/red, y re-aplica en navegaciones SPA (`yt-navigate-finish`).
///
/// POR QUÉ EXISTE:
/// Permite activar o desactivar el Modo Música al instante desde la barra de navegación
/// y la pestaña de YouTube sin provocar recargas destructivas (< 145 líneas).
abstract final class BrowserYouTubeMusicModeScript {
  const BrowserYouTubeMusicModeScript._();

  /// Genera el script idempotente para activar o desactivar el Modo Música en vivo.
  static String setEnabledScript(bool enabled) =>
      '${BrowserYtAudioOnlyEngine.script}\n$_installScript\nwindow.__nanoSetYouTubeMusicMode(${enabled ? 'true' : 'false'});';

  static const String _installScript = r'''
  (function() {
    if (window.__nanoSetYouTubeMusicMode) return;

    const styleId = '__nano-yt-music-mode-style';
    let adoptedSheet = null;
    let navTimer = null;
    let listenersAttached = false;
    let lastQualityVideoId = '';
    window.__nanoYouTubeMusicMode = false;

    // Usa el getter nativo guardado antes del override de visibilidad para detectar 2º plano real.
    const isHidden = () => (typeof window.__nanoNativeHidden === 'function' ? window.__nanoNativeHidden() : document.hidden);

    // Selectores visuales ajenos a la escucha musical y Modo Ambiente GPU.
    // Nunca altera overflow/transform de html/body ni controles del reproductor.
    const musicCss =
      'ytm-reel-shelf-renderer, ytd-reel-shelf-renderer, ytm-shorts-lockup-view-model, ' +
      'ytm-merch-shelf-renderer, ytd-merch-shelf-renderer, ytm-statement-banner-renderer, ' +
      'ytm-animated-thumbnail-overlay-view-model, #mouseover-overlay, #hover-overlays, ' +
      '#cinematics, ytd-watch-flexy #cinematics, .ytp-ambient-light, ' +
      'ytm-ambient-background-renderer, #ambient-container { display: none !important; }';

    function isYouTubeHost() {
      const h = (location.hostname || '').toLowerCase();
      return h === 'youtube.com' || h.endsWith('.youtube.com') ||
        h === 'youtube-nocookie.com' || h.endsWith('.youtube-nocookie.com');
    }

    function toggleStyleSheet(active) {
      try {
        if (document.adoptedStyleSheets) {
          if (active && !adoptedSheet) {
            adoptedSheet = new CSSStyleSheet();
            adoptedSheet.replaceSync(musicCss);
          }
          if (adoptedSheet) {
            const list = Array.from(document.adoptedStyleSheets);
            const present = list.includes(adoptedSheet);
            if (active && !present) document.adoptedStyleSheets = [...list, adoptedSheet];
            else if (!active && present) document.adoptedStyleSheets = list.filter(s => s !== adoptedSheet);
          }
          return;
        }
      } catch (_) {}
      let st = document.getElementById(styleId);
      if (active && !st) {
        st = document.createElement('style');
        st.id = styleId;
        st.textContent = musicCss;
        (document.head || document.documentElement).appendChild(st);
      } else if (!active && st) {
        st.remove();
      }
    }

    // Ajusta calidad como máximo una vez por vídeo y nunca en segundo plano (evita reiniciar el decodificador HW).
    function applyPlayerQuality(musicActive, force) {
      if (isHidden()) return;
      const player = document.querySelector('#movie_player, .html5-video-player');
      if (!player || typeof player.setPlaybackQualityRange !== 'function') return;
      if (player.classList.contains('ad-showing') ||
          player.classList.contains('ad-interrupting')) return;
      try {
        const vid = player.getVideoData?.()?.video_id || location.href;
        if (musicActive) {
          if (!force && lastQualityVideoId === vid) return;
          lastQualityVideoId = vid;
          player.setPlaybackQualityRange('small', 'small');
          player.setPlaybackQuality?.('small');
        } else {
          lastQualityVideoId = '';
          player.setPlaybackQualityRange('small', 'hd1080');
        }
      } catch (_) {}
    }

    function scheduleQualitySync() {
      if (!window.__nanoYouTubeMusicMode || !isYouTubeHost() || isHidden()) return;
      if (navTimer) clearTimeout(navTimer);
      navTimer = setTimeout(() => {
        navTimer = null;
        if (window.__nanoYouTubeMusicMode && !isHidden()) applyPlayerQuality(true, false);
      }, 450);
    }

    function ensureListeners() {
      if (listenersAttached) return;
      listenersAttached = true;
      const syncSpa = () => queueMicrotask(() => {
        if (!isYouTubeHost()) return;
        const active = !!window.__nanoYouTubeMusicMode;
        const root = document.documentElement;
        if (root) {
          if (active) root.setAttribute('data-nano-music-mode', '1');
          else root.removeAttribute('data-nano-music-mode');
        }
        toggleStyleSheet(active);
        if (active) {
          scheduleQualitySync();
          window.__nanoSyncAudioOnly?.(true);
        }
      });
      if (!window.__nanoYtHistoryHooked) {
        window.__nanoYtHistoryHooked = true;
        const origPush = history.pushState;
        const origReplace = history.replaceState;
        history.pushState = function() { const r = origPush.apply(this, arguments); syncSpa(); return r; };
        history.replaceState = function() { const r = origReplace.apply(this, arguments); syncSpa(); return r; };
      }
      window.addEventListener('popstate', syncSpa, { passive: true });
      window.addEventListener('yt-navigate-finish', syncSpa, { passive: true });
      window.addEventListener('pagehide', () => {
        lastQualityVideoId = '';
        if (navTimer) { clearTimeout(navTimer); navTimer = null; }
      }, { passive: true });
    }

    window.__nanoSetYouTubeMusicMode = function(enabled) {
      const active = !!enabled && isYouTubeHost();
      window.__nanoYouTubeMusicMode = active;
      window.__nanoMusicAudioEco = active;
      const root = document.documentElement;
      if (root) {
        if (active) root.setAttribute('data-nano-music-mode', '1');
        else root.removeAttribute('data-nano-music-mode');
      }
      toggleStyleSheet(active);
      if (active) ensureListeners();
      if (isYouTubeHost()) applyPlayerQuality(active, true);
      window.__nanoSyncAudioOnly?.(active);
      return active;
    };
  })();
  ''';
}
