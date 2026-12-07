/// QUÉ HACE:
/// Transforma los feeds de música y vídeo (especialmente `m.youtube.com`) en una
/// cuadrícula adaptativa de tarjetas ("Vista en cuadro") que aprovecha el 100% del
/// ancho y las esquinas de la pantalla sin solapamientos ni recargas de página.
///
/// CÓMO FUNCIONA:
/// - Expone `window.__nanoSyncMusicGrid(enabled, scale)` que inyecta o retira en `< 16ms`
///   la hoja `#__nano-music-grid-style` con CSS Grid responsivo (`repeat(auto-fill, minmax(...))`).
/// - Usa `:has(...)` para aplicar cuadrícula exclusivamente a listas que contienen tarjetas
///   reales de vídeo/música, dejando cabeceras, reproductor, chips y comentarios a ancho completo (`1 / -1`).
/// - Aplica `contain: layout style` en cada tarjeta para mantener 90/120 Hz durante scroll rápido.
///
/// POR QUÉ EXISTE:
/// Permite al usuario alternar en caliente entre la vista miniatura en columna centrada y
/// un mosaico profesional de múltiples columnas que muestra de 2x a 4x más música en pantalla.
abstract final class BrowserMusicGridScript {
  static const String script = r'''
  (function() {
    if (window.__nanoSyncMusicGrid) return;
    const styleId = '__nano-music-grid-style';

    const gridCss = `
      ytm-rich-grid-renderer .rich-grid-renderer-contents,
      ytm-playlist-video-list-renderer > lazy-list,
      lazy-list:has(> ytm-video-with-context-renderer),
      lazy-list:has(> ytm-compact-video-renderer),
      lazy-list:has(> ytm-compact-radio-renderer),
      lazy-list:has(> yt-lockup-view-model),
      lazy-list:has(> ytm-rich-item-renderer) {
        display: grid !important;
        grid-template-columns: repeat(auto-fill, minmax(var(--nano-grid-min, 172px), 1fr)) !important;
        gap: 10px !important;
        padding: 8px 10px !important;
        box-sizing: border-box !important;
        align-items: start !important;
        width: 100% !important;
      }
      ytm-rich-grid-renderer .rich-grid-renderer-contents > :not(ytm-rich-item-renderer):not(ytm-video-with-context-renderer):not(yt-lockup-view-model),
      lazy-list:has(> ytm-video-with-context-renderer) > :not(ytm-video-with-context-renderer):not(ytm-compact-video-renderer):not(ytm-compact-radio-renderer):not(ytm-radio-renderer):not(yt-lockup-view-model):not(ytm-rich-item-renderer):not(ytm-playlist-video-renderer),
      lazy-list:has(> ytm-compact-video-renderer) > :not(ytm-video-with-context-renderer):not(ytm-compact-video-renderer):not(ytm-compact-radio-renderer):not(ytm-radio-renderer):not(yt-lockup-view-model),
      lazy-list:has(> yt-lockup-view-model) > :not(yt-lockup-view-model):not(ytm-video-with-context-renderer):not(ytm-compact-video-renderer):not(ytm-compact-radio-renderer) {
        grid-column: 1 / -1 !important;
        width: 100% !important;
      }
      lazy-list > ytm-video-with-context-renderer,
      lazy-list > ytm-compact-video-renderer,
      lazy-list > ytm-compact-radio-renderer,
      lazy-list > ytm-radio-renderer,
      lazy-list > yt-lockup-view-model,
      lazy-list > ytm-playlist-video-renderer,
      .rich-grid-renderer-contents > ytm-rich-item-renderer {
        width: 100% !important;
        max-width: 100% !important;
        min-width: 0 !important;
        margin: 0 !important;
        padding: 6px !important;
        box-sizing: border-box !important;
        border-radius: 12px !important;
        background: rgba(128, 128, 128, 0.08) !important;
        overflow: hidden !important;
        contain: layout style;
      }
      lazy-list ytm-media-item,
      lazy-list .media-item,
      lazy-list .compact-media-item,
      lazy-list .yt-lockup-view-model,
      .rich-grid-renderer-contents ytm-media-item,
      .rich-grid-renderer-contents .media-item {
        display: flex !important;
        flex-direction: column !important;
        align-items: stretch !important;
        width: 100% !important;
        max-width: 100% !important;
        min-width: 0 !important;
        gap: 6px !important;
        padding: 0 !important;
        margin: 0 !important;
      }
      lazy-list .media-item-thumbnail-container,
      lazy-list .large-media-item-thumbnail-container,
      lazy-list .compact-media-item-image,
      lazy-list .yt-lockup-view-model__content-image,
      .rich-grid-renderer-contents .media-item-thumbnail-container,
      .rich-grid-renderer-contents .yt-lockup-view-model__content-image {
        width: 100% !important;
        min-width: 0 !important;
        max-width: 100% !important;
        height: auto !important;
        aspect-ratio: 16 / 9 !important;
        border-radius: 9px !important;
        overflow: hidden !important;
        margin: 0 !important;
      }
      lazy-list .channel-thumbnail-icon,
      .rich-grid-renderer-contents .channel-thumbnail-icon {
        display: none !important;
      }
      lazy-list .details,
      lazy-list .media-item-info,
      lazy-list .compact-media-item-metadata,
      lazy-list .yt-lockup-view-model__metadata,
      .rich-grid-renderer-contents .details,
      .rich-grid-renderer-contents .media-item-info {
        width: 100% !important;
        min-width: 0 !important;
        padding: 2px 2px 0 !important;
        margin: 0 !important;
        box-sizing: border-box !important;
      }
      lazy-list h3,
      lazy-list .media-item-headline,
      lazy-list .compact-media-item-headline,
      lazy-list .yt-lockup-metadata-view-model__title,
      .rich-grid-renderer-contents h3,
      .rich-grid-renderer-contents .media-item-headline {
        display: -webkit-box !important;
        -webkit-line-clamp: 2 !important;
        -webkit-box-orient: vertical !important;
        overflow: hidden !important;
        font-size: 12.5px !important;
        line-height: 1.28 !important;
        white-space: normal !important;
      }
      #player-container-id, .player-container, ytm-player, #movie_player {
        width: 100% !important;
        max-width: 100% !important;
      }
    `;

    window.__nanoSyncMusicGrid = function(enabled, scale) {
      const root = document.documentElement;
      const host = location.hostname.toLowerCase();
      const isYt = host === 'youtube.com' || host.endsWith('.youtube.com');
      let style = document.getElementById(styleId);
      if (!enabled || !isYt) {
        if (style) style.remove();
        root.style.removeProperty('--nano-grid-min');
        return;
      }
      const s = Number(scale) || 1;
      const minPx = s >= 0.85 ? 162 : (s >= 0.55 ? 186 : 212);
      root.style.setProperty('--nano-grid-min', minPx + 'px');
      if (!style) {
        style = document.createElement('style');
        style.id = styleId;
        style.textContent = gridCss;
        (document.head || root).appendChild(style);
      }
    };
  })();
  ''';
}
