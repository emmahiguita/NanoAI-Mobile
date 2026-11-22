import '../domain/browser_zoom_range.dart';

// QUÉ: Scripts de inyección de zoom CSS y viewport adapters para Nano Browser.
// CÓMO: Permite zoom libre desde 5% (0.05) hasta 500% (5.0) en raíz html sin distorsionar el sitio.
// POR QUÉ: Otorga escalado continuo libre sin límites artificiales (< 100 líneas).
class BrowserZoomScripts {
  const BrowserZoomScripts._();

  static const installZoomScript =
      """
  (function() {
    if (window.__nanoApplyZoom) return;
    const root = document.documentElement;
    let originalZoom;
    let originalPriority;
    let baseZoom;
    window.__nanoZoomLevel = 1;
    window.__nanoApplyZoom = function(value) {
      const scale = Math.max(${BrowserZoomRange.minimum}, Math.min(${BrowserZoomRange.maximum}, Number(value) || 1));
      if (scale === window.__nanoZoomLevel) return scale;
      if (scale === 1) {
        if (originalZoom) root.style.setProperty('zoom', originalZoom, originalPriority);
        else root.style.removeProperty('zoom');
        root.style.removeProperty('-webkit-text-size-adjust');
        root.style.removeProperty('overflow-x');
      } else {
        // Lee el estilo del sitio solo al iniciar un zoom real, tras cargar su CSS.
        if (window.__nanoZoomLevel === 1) {
          originalZoom = root.style.getPropertyValue('zoom');
          originalPriority = root.style.getPropertyPriority('zoom');
          baseZoom = parseFloat(getComputedStyle(root).zoom) || 1;
        }
        root.style.setProperty('-webkit-text-size-adjust', 'none', 'important');
        root.style.setProperty('zoom', String(baseZoom * scale), 'important');
        root.style.setProperty('overflow-x', 'auto', 'important');
      }
      window.__nanoZoomLevel = scale;
      return scale;
    };
  })();
  """;

  /// Actualiza la misma escala que consulta el siguiente gesto de pellizco.
  static String setZoomLevelScript(double scale) {
    final safeScale = BrowserZoomRange.normalize(scale);
    return '$installZoomScript window.__nanoApplyZoom($safeScale);';
  }

  /// Mide a escala natural, para no acumular reducciones en cada pulsación.
  static const fitToScreenOverviewScript =
      """
  $installZoomScript
  (function() {
    const previous = window.__nanoZoomLevel || 1;
    window.__nanoApplyZoom(1);
    const root = document.documentElement;
    const width = Math.max(root.scrollWidth, document.body?.scrollWidth || 0);
    const viewport = root.clientWidth || window.innerWidth;
    const ratio = width > 0 ? Math.min(viewport / width, 1) : 1;
    window.__nanoApplyZoom(previous);
    return Math.max(${BrowserZoomRange.minimum}, ratio);
  })();
  """;

  /// El modo móvil restaura el viewport permitiendo reducción libre desde 5%.
  static const mobileViewportAdapterScript =
      """
  (function() {
    const content = 'width=device-width, initial-scale=1, minimum-scale=${BrowserZoomRange.minimum}, maximum-scale=${BrowserZoomRange.maximum}, user-scalable=yes, viewport-fit=cover';
    const applyViewport = function() {
      const head = document.head;
      if (!head) return false;
      const viewports = document.querySelectorAll('meta[name="viewport"]');
      let vp = viewports.length ? viewports[0] : null;
      if (!vp) {
        vp = document.createElement('meta');
        vp.name = 'viewport';
        head.prepend(vp);
      }
      vp.setAttribute('content', content);
      for (let i = 1; i < viewports.length; i++) viewports[i].remove();
      return true;
    };
    applyViewport();
    document.addEventListener('DOMContentLoaded', applyViewport, { once: true });
    window.addEventListener('pageshow', applyViewport, { once: true });
  })();
  """;

  static const adaptiveDesktopViewportAdapterScript =
      mobileViewportAdapterScript;

  /// El motor nativo calcula el overview de escritorio con reducción libre permitida.
  static const desktopViewportAdapterScript =
      """
  (function() {
    let vp = document.querySelector('meta[name="viewport"]');
    if (!vp) {
      vp = document.createElement('meta');
      vp.name = 'viewport';
      (document.head || document.documentElement).appendChild(vp);
    }
    vp.content = 'width=1280, minimum-scale=${BrowserZoomRange.minimum}, maximum-scale=${BrowserZoomRange.maximum}, user-scalable=yes';
  })();
  """;
}
