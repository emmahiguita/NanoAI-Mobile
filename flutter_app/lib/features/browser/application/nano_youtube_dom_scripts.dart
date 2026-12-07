// nano_youtube_dom_scripts.dart — Scripts DOM síncronos para controlar YouTube móvil y escritorio.
//
// QUÉ HACE:
// Provee scripts JS compatibles con `evaluateJavascript` para:
// - Hacer clic en el resultado N-ésimo real tanto en `m.youtube.com` (`ytm-*`) como en
//   `www.youtube.com` (`ytd-*`), deduplicando por ID de vídeo (`v=`) y excluyendo anuncios.
// - Reproducir/desmutear delegando en `__nanoMediaBridge` para mantener coherente `userPaused`.
// - Listar los primeros 5 títulos visibles en vista móvil, miniatura, cuadrícula o escritorio.
//
// POR QUÉ EXISTE:
// Unifica comandos por voz/chat con el motor multimedia de Nano Browser (< 199 líneas, SRP).
library;

abstract final class NanoYouTubeDomScripts {
  /// Hace clic en el resultado real [indexOneBased] (1 = primero) en YouTube móvil o escritorio.
  static String clickResultAt(int indexOneBased) {
    final idx = (indexOneBased - 1).clamp(0, 19);
    return '''
      (() => {
        if (location.pathname.indexOf('/watch') === 0 && $idx === 0) {
          return JSON.stringify({ state: 'on_watch' });
        }
        const cardSel = 'ytm-video-with-context-renderer,ytm-compact-video-renderer,ytd-video-renderer,ytd-rich-item-renderer,ytd-compact-video-renderer';
        const adSel = 'ytm-promoted-sparkles-web-renderer,ytm-promoted-video-renderer,ytd-ad-slot-renderer,ytd-in-feed-ad-layout-renderer,[data-ad-impressions]';
        const links = Array.from(document.querySelectorAll(cardSel + ' a[href*="/watch?v="]'));
        const pool = links.length ? links : Array.from(document.querySelectorAll('a[href*="/watch?v="]'));
        const seenIds = new Set();
        const unique = [];
        for (const a of pool) {
          if (a.closest(adSel)) continue;
          try {
            const vid = new URL(a.href, location.href).searchParams.get('v') || '';
            if (!vid || seenIds.has(vid)) continue;
            seenIds.add(vid);
            unique.push(a);
          } catch (_) {}
        }
        if (unique.length === 0) return JSON.stringify({ state: 'loading' });
        const target = unique[$idx];
        if (!target) return JSON.stringify({ state: 'out_of_range', count: unique.length });
        const card = target.closest(cardSel);
        const title = (card?.querySelector('h3,#video-title,.media-item-headline')?.textContent || target.textContent || '').replace(/\\s+/g, ' ').trim();
        target.click();
        return JSON.stringify({ state: 'clicked', title });
      })();
    ''';
  }

  /// Solicita reproducción mediante `__nanoMediaBridge` o respaldo directo sobre `#movie_player`.
  static const String playVideoScript = r'''
    (() => {
      const p = document.querySelector('#movie_player, .html5-video-player');
      const video = p?.querySelector('video') || document.querySelector('video');
      if (!video) return JSON.stringify({ state: 'no_video', title: document.title || '' });
      if (window.__nanoMediaBridge?.command) {
        try { window.__nanoMediaBridge.command('play'); } catch (_) {}
      }
      if (video.muted) {
        try { video.muted = false; } catch (_) {}
        try { p?.unMute?.(); } catch (_) {}
      }
      if (video.paused) {
        try { p?.playVideo?.(); } catch (_) {}
        try { video.play(); } catch (_) {}
        if (video.paused) {
          const btn = document.querySelector('.ytp-large-play-button, button[aria-label*="Reproducir"], button[aria-label*="Play"]');
          if (btn) btn.click();
        }
      }
      return JSON.stringify({
        state: video.paused ? 'play_requested' : 'playing',
        title: (document.title || '').replace(/\s*-\s*YouTube.*$/i, '').trim()
      });
    })();
  ''';

  /// Verifica si `<video>` quedó reproduciéndose o bloqueado por autoplay.
  static const String checkPlayingScript = r'''
    (() => {
      const video = document.querySelector('#movie_player video, video');
      if (!video) return JSON.stringify({ state: 'no_video' });
      return JSON.stringify({
        state: video.paused ? 'autoplay_blocked' : 'playing',
        title: (document.title || '').replace(/\s*-\s*YouTube.*$/i, '').trim()
      });
    })();
  ''';

  /// Extrae hasta 5 títulos visibles de resultados tanto en `m.youtube.com` como en `www.youtube.com`.
  static const String listVisibleResultsScript = r'''
    (() => {
      const cards = Array.from(document.querySelectorAll(
        'ytm-video-with-context-renderer,ytd-video-renderer,ytd-rich-item-renderer'
      ));
      const items = [];
      for (const card of cards) {
        if (card.closest('ytm-promoted-sparkles-web-renderer,ytd-ad-slot-renderer')) continue;
        const titleEl = card.querySelector('#video-title, h3, h4, .media-item-headline, a[href*="/watch?v="]');
        const text = (titleEl?.textContent || '').replace(/\s+/g, ' ').trim();
        if (text && !items.includes(text)) items.push(text);
        if (items.length >= 5) break;
      }
      return JSON.stringify({ state: items.length ? 'ok' : 'empty', items });
    })();
  ''';

  /// Desplaza verticalmente la página activa dentro de Nano Browser.
  static String scrollScript({required bool down}) {
    final delta = down ? 650 : -650;
    return '''
      (() => {
        window.scrollBy({ top: $delta, behavior: 'smooth' });
        return JSON.stringify({ state: 'scrolled', y: window.scrollY || 0 });
      })();
    ''';
  }
}
