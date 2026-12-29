import 'package:flutter/foundation.dart';
import '../domain/browser_zoom_range.dart';
import 'browser_miniature_height_sync.dart';
import 'browser_miniature_tap_guard.dart';
import 'browser_music_grid_script.dart';
import 'browser_viewport_scripts.dart';

/// QUÉ HACE:
/// Coordina la escala libre (5%–500%), la vista en columna centrada y la "Vista en cuadro"
/// (mosaico completo de esquina a esquina) sobre el documento web activo.
///
/// CÓMO FUNCIONA:
/// - Conecta [BrowserMusicGridScript] y [BrowserMiniatureHeightSync] sobre `document.body`.
/// - En `grid = false` (`< 100%`) centra la columna miniatura (`width: 100%`, `top center`).
/// - En `grid = true` (`< 100%`) expande `body` a `(100 / scale)%` con `top left`, llenando
///   cada rincón de la pantalla con tarjetas de música de múltiples columnas sin recargar.
///
/// POR QUÉ EXISTE:
/// Ofrece ambas experiencias visuales con fluidez nativa a 90/120 Hz (< 145 líneas).
class BrowserZoomScripts {
  const BrowserZoomScripts._();

  static const installZoomScript =
      """
  ${BrowserMusicGridScript.script}
  ${BrowserMiniatureHeightSync.script}
  (function() {
    if (window.__nanoApplyZoom) return;
    const root = document.documentElement;
    const hs = window.__nanoZoomHeightSync;
    let pendingScale = null, waitingBody = false;

    window.__nanoZoomLevel = 1;
    window.__nanoGridMode = false;

    function syncSheetScrollFix(active, scale) {
      const id = '__nano-sheet-scroll-fix';
      let style = document.getElementById(id);
      if (!active) {
        if (style) style.remove();
        root.style.removeProperty('--nano-zoom-scale');
        return;
      }
      root.style.setProperty('--nano-zoom-scale', String(scale));
      if (!style) {
        style = document.createElement('style');
        style.id = id;
        // Restaura scroll táctil real en sábanas/bottom-sheets (ej. Mix/Playlist de YouTube) bajo transform.
        style.textContent = 'ytm-engagement-panel-section-list-renderer,ytm-playlist-panel-renderer{max-height:calc((100dvh / var(--nano-zoom-scale,1)) - 200px)!important;overflow-y:auto!important;-webkit-overflow-scrolling:touch!important;touch-action:pan-y!important;overscroll-behavior-y:contain!important;}ytm-engagement-panel-section-list-renderer .engagement-panel-content,ytm-playlist-panel-renderer .playlist-panel-content,ytm-playlist-panel-renderer .playlist-items{overflow-y:auto!important;-webkit-overflow-scrolling:touch!important;touch-action:pan-y!important;padding-bottom:140px!important;}';
        (document.head || root).appendChild(style);
      }
    }

    function applyCurrentLayout(scale, grid, forceReflow) {
      const body = document.body;
      if (!body) {
        pendingScale = scale;
        if (!waitingBody) {
          waitingBody = true;
          document.addEventListener('DOMContentLoaded', function() {
            waitingBody = false;
            if (pendingScale !== null) {
              const t = pendingScale;
              pendingScale = null;
              applyCurrentLayout(t, window.__nanoGridMode, true);
            }
          }, { once: true });
        }
        return scale;
      }
      pendingScale = null;
      if (!forceReflow && Math.abs(scale - window.__nanoZoomLevel) < 0.0001 && hs.getTrackedBody() === body) {
        return scale;
      }
      const vpMeta = document.querySelector('meta[name="viewport"]');
      if (vpMeta && new RegExp('\\bwidth\\s*=\\s*\\d+', 'i').test(vpMeta.content || '')) {
        hs.restoreAll();
        syncSheetScrollFix(false, 1);
        window.__nanoSyncMusicGrid?.(false, 1);
        window.__nanoSyncMiniatureHitGuard?.(false);
        const dz = Math.max(0.25, Math.min(4.0, scale));
        root.style.removeProperty('zoom');
        if (Math.abs(dz - 1) >= 0.005) body.style.setProperty('zoom', dz.toFixed(3));
        else body.style.removeProperty('zoom');
        window.__nanoZoomLevel = dz;
        return dz;
      }
      if (Math.abs(scale - 1) < 0.0001 && !grid) {
        hs.restoreAll();
        syncSheetScrollFix(false, 1);
        window.__nanoZoomLevel = 1;
        window.__nanoSyncMusicGrid?.(false, 1);
        window.__nanoSyncMiniatureHitGuard?.(false);
        return 1;
      }
      hs.snapshot(body);
      window.__nanoSyncMusicGrid?.(grid, scale);
      if (Math.abs(scale - 1) < 0.0001 && grid) {
        hs.restoreBase(body);
        body.style.setProperty('padding-bottom', '124px', 'important');
        window.__nanoZoomLevel = 1;
        window.__nanoSyncMiniatureHitGuard?.(false);
        return 1;
      }
      root.style.removeProperty('zoom');
      root.style.setProperty('-webkit-text-size-adjust', 'none', 'important');
      body.style.removeProperty('zoom');
      body.style.setProperty('box-sizing', 'border-box', 'important');
      body.style.setProperty('padding-bottom', Math.round(124 / Math.min(scale, 1)) + 'px', 'important');
      body.style.setProperty('transform', 'scale(' + scale + ')', 'important');
      ['overflow-y', 'touch-action'].forEach(p => { root.style.removeProperty(p); body.style.removeProperty(p); });
      if (scale < 1) {
        // Usa overflow-x: clip (nunca hidden/auto) y deja libre overflow-y/touch-action
        // para preservar el scroll nativo a 90/120 Hz y carruseles horizontales en YouTube.
        root.style.setProperty('overflow-x', 'clip', 'important');
        body.style.setProperty('width', grid ? (100 / scale).toFixed(4) + '%' : '100%', 'important');
        body.style.setProperty('transform-origin', grid ? 'top left' : 'top center', 'important');
        hs.resetMarginCache(); hs.syncHeight(scale, true); hs.observe(true);
        syncSheetScrollFix(true, scale);
      } else {
        hs.observe(false); syncSheetScrollFix(false, scale); hs.resetMarginCache();
        body.style.removeProperty('margin-bottom');
        body.style.setProperty('width', '100%', 'important');
        root.style.setProperty('overflow-x', 'visible', 'important');
        body.style.setProperty('transform-origin', 'top left', 'important');
      }
      window.__nanoZoomLevel = scale;
      window.__nanoSyncMiniatureHitGuard?.(true);
      return scale;
    }

    window.__nanoApplyZoom = function(value) {
      const s = Math.max(${BrowserZoomRange.minimum}, Math.min(${BrowserZoomRange.maximum}, Number(value) || 1));
      return applyCurrentLayout(s, !!window.__nanoGridMode, false);
    };

    window.__nanoSetGridMode = function(enabled) {
      const next = !!enabled;
      if (next === window.__nanoGridMode && document.body === hs.getTrackedBody()) return next;
      window.__nanoGridMode = next;
      applyCurrentLayout(window.__nanoZoomLevel || 1, next, true);
      const maxScroll = Math.max(0, (document.scrollingElement?.scrollHeight || 0) - window.innerHeight);
      if (window.scrollY > maxScroll) window.scrollTo({ top: maxScroll, behavior: 'instant' });
      return next;
    };
  })();
  """;

  static bool get _isNativeDesktop =>
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.linux;

  static String setZoomLevelScript(double scale) {
    final safeScale = BrowserZoomRange.normalize(scale);
    if (_isNativeDesktop) {
      // En WebView2/escritorio usa `zoom` nativo compensando ancho/alto mínimo para evitar franjas.
      final reset = (safeScale - 1.0).abs() < 0.005;
      final pct = (100.0 / safeScale).toStringAsFixed(4);
      final z = safeScale.toStringAsFixed(3);
      return '''
(function() {
  try {
    window.__nanoZoomHeightSync?.restoreAll();
    const r = document.documentElement, b = document.body;
    r.style.removeProperty('overflow-x');
    if (b) {
      ['transform','transform-origin','margin-bottom','padding-bottom','width'].forEach(p => b.style.removeProperty(p));
    }
    if ($reset) {
      r.style.removeProperty('zoom'); r.style.removeProperty('width'); r.style.removeProperty('min-height');
    } else {
      r.style.setProperty('zoom', '$z');
      r.style.setProperty('width', '$pct%', 'important');
      r.style.setProperty('min-height', '$pct%', 'important');
    }
    window.__nanoZoomLevel = $safeScale;
  } catch (_) {}
})();''';
    }
    return '${BrowserMiniatureTapGuard.script}\n$installZoomScript\nwindow.__nanoApplyZoom($safeScale);';
  }

  static String setGridModeScript(bool enabled) =>
      '${BrowserMiniatureTapGuard.script}\n$installZoomScript\nwindow.__nanoSetGridMode(${enabled ? 'true' : 'false'});';

  static const fitToScreenOverviewScript =
      '$installZoomScript\n${BrowserViewportScripts.fitToScreenOverview}';
  static const mobileViewportAdapterScript = BrowserViewportScripts.mobile;
  static const adaptiveDesktopViewportAdapterScript =
      BrowserViewportScripts.adaptiveDesktop;
  static const desktopViewportAdapterScript = BrowserViewportScripts.desktop;
}
