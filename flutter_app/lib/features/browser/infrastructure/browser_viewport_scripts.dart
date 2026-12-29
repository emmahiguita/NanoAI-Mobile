import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../domain/browser_zoom_range.dart';

/// QUÉ HACE:
/// Centraliza los adaptadores JS de `<meta name="viewport">` para los modos móvil,
/// escritorio adaptativo y escritorio completo (1280px) en Nano Browser.
///
/// CÓMO FUNCIONA:
/// - `mobile`: fija `width=device-width, initial-scale=1` eliminando etiquetas `<meta>`
///   duplicadas para preservar el layout nativo mientras el motor CSS gestiona el zoom.
/// - `desktop`: impone un lienzo virtual de `1280px` tanto en `AT_DOCUMENT_START` como en
///   `DOMContentLoaded` y `pageshow`, impidiendo que el `<head>` del sitio sobrescriba el
///   modo escritorio con `width=device-width`.
///
/// POR QUÉ EXISTE:
/// Garantiza que la Vista Escritorio mantenga ancho real de PC (1280px) ajustado a pantalla
/// (`loadWithOverviewMode`) sin conflictos con el zoom CSS ni desbordamientos.
abstract final class BrowserViewportScripts {
  /// Restaura el viewport móvil 1:1 en Android donde el pinch CSS gestiona el zoom.
  static const String mobile = """
  (function() {
    const content = 'width=device-width, initial-scale=1, minimum-scale=1, maximum-scale=1, user-scalable=no, viewport-fit=cover, interactive-widget=resizes-content';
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
      if (vp.getAttribute('content') !== content) vp.setAttribute('content', content);
      for (let i = 1; i < viewports.length; i++) viewports[i].remove();
      return true;
    };
    applyViewport();
    document.addEventListener('DOMContentLoaded', applyViewport, { once: true });
    window.addEventListener('pageshow', applyViewport, { once: true });
    if (window.visualViewport && !window.__nanoVvKeyboardGuard) {
      window.__nanoVvKeyboardGuard = true;
      window.visualViewport.addEventListener('resize', function() {
        const s = window.__nanoZoomLevel || 1;
        if (s < 1) window.__nanoZoomHeightSync?.syncHeight?.(s, true);
        const ae = document.activeElement;
        if (ae && (ae.tagName === 'INPUT' || ae.tagName === 'TEXTAREA' || ae.isContentEditable)) {
          try { ae.scrollIntoView({ block: 'nearest', inline: 'nearest' }); } catch (_) {}
        }
      }, { passive: true });
    }
  })();
  """;

  /// Viewport móvil iOS: desbloquea pinch-to-zoom nativo en WKWebView/UIScrollView
  /// sin sobrescribir anchos numéricos de escritorio ni duplicar etiquetas `<meta>`.
  static const String mobileIos = """
  (function() {
    const unlock = function() {
      const head = document.head;
      if (!head) return false;
      const viewports = document.querySelectorAll('meta[name="viewport"]');
      let vp = viewports.length ? viewports[0] : null;
      if (!vp) {
        vp = document.createElement('meta');
        vp.name = 'viewport';
        vp.setAttribute('content', 'width=device-width, initial-scale=1, minimum-scale=0.5, maximum-scale=5.0, user-scalable=yes, viewport-fit=cover');
        head.prepend(vp);
        return true;
      }
      const raw = vp.getAttribute('content') || '';
      const kept = raw.split(',').map(s => s.trim()).filter(Boolean).filter(part => {
        const k = part.split('=')[0].trim().toLowerCase();
        return k && !['user-scalable', 'minimum-scale', 'maximum-scale'].includes(k);
      });
      if (!kept.some(p => /^width\\s*=/i.test(p))) kept.unshift('width=device-width');
      if (!kept.some(p => /^initial-scale\\s*=/i.test(p))) kept.push('initial-scale=1');
      kept.push('minimum-scale=0.25', 'maximum-scale=5.0', 'user-scalable=yes');
      const next = kept.join(', ');
      if (raw !== next) vp.setAttribute('content', next);
      for (let i = 1; i < viewports.length; i++) viewports[i].remove();
      return true;
    };
    const unlockTouch = function() {
      if (document.documentElement) {
        document.documentElement.style.setProperty('touch-action', 'manipulation');
      }
    };
    unlock();
    unlockTouch();
    document.addEventListener('DOMContentLoaded', function() { unlock(); unlockTouch(); }, { once: true });
    window.addEventListener('pageshow', function() { unlock(); unlockTouch(); }, { passive: true });
    window.addEventListener('yt-navigate-finish', unlock, { passive: true });
    if (window.visualViewport && !window.__nanoVvKeyboardGuard) {
      window.__nanoVvKeyboardGuard = true;
      window.visualViewport.addEventListener('resize', function() {
        const ae = document.activeElement;
        if (ae && (ae.tagName === 'INPUT' || ae.tagName === 'TEXTAREA' || ae.isContentEditable)) {
          try { ae.scrollIntoView({ block: 'nearest', inline: 'nearest' }); } catch (_) {}
        }
      }, { passive: true });
    }
  })();
  """;

  /// Conserva el ancho del dispositivo cuando un sitio con identidad desktop requiere layout fluido.
  static const String adaptiveDesktop = mobile;

  /// Configura lienzo escritorio ergonómico (1024px vertical / 1280px horizontal) con zoom táctil fluido.
  static const String desktop = """
  (function() {
    const applyDesktopViewport = function() {
      const isLandscape = window.matchMedia
        ? window.matchMedia('(orientation: landscape)').matches
        : (window.innerWidth > window.innerHeight);
      const w = isLandscape ? 1280 : 1024;
      const scrW = window.screen?.width || 390;
      const scrH = window.screen?.height || 844;
      const sw = isLandscape ? Math.max(scrW, scrH) : Math.min(scrW, scrH);
      const initScale = Math.max(${BrowserZoomRange.minimum}, Math.min(1, sw / w)).toFixed(3);
      const content = 'width=' + w + ', initial-scale=' + initScale + ', minimum-scale=${BrowserZoomRange.minimum}, maximum-scale=${BrowserZoomRange.maximum}, user-scalable=yes, viewport-fit=cover, interactive-widget=resizes-content';
      const container = document.head || document.documentElement;
      if (!container) return false;
      const viewports = document.querySelectorAll('meta[name="viewport"]');
      let vp = viewports.length ? viewports[0] : null;
      if (!vp) {
        vp = document.createElement('meta');
        vp.name = 'viewport';
        container.prepend(vp);
      } else if (document.head && vp.parentNode !== document.head) {
        document.head.prepend(vp);
      }
      if (vp.getAttribute('content') !== content) vp.setAttribute('content', content);
      for (let i = 1; i < viewports.length; i++) viewports[i].remove();
      return true;
    };
    applyDesktopViewport();
    document.addEventListener('DOMContentLoaded', applyDesktopViewport, { once: true });
    window.addEventListener('pageshow', applyDesktopViewport, { once: true });
    window.addEventListener('orientationchange', applyDesktopViewport);
  })();
  """;

  static const String viewportGroup = 'nano_viewport';

  /// Mide el ancho natural del documento sin disparar eventos `resize` ni parpadeos.
  static const String fitToScreenOverview = """
  (function() {
    const root = document.documentElement, body = document.body;
    const rTf = root.style.getPropertyValue('transform'), rPr = root.style.getPropertyPriority('transform');
    const bTf = body ? body.style.getPropertyValue('transform') : '';
    const bPr = body ? body.style.getPropertyPriority('transform') : '';
    root.style.setProperty('transform', 'none', 'important');
    if (body) body.style.setProperty('transform', 'none', 'important');
    const vp = document.querySelector('meta[name="viewport"]');
    const declaredMatch = vp ? (vp.content || '').match(/\\bwidth\\s*=\\s*(\\d+)/i) : null;
    const declaredW = declaredMatch ? Number(declaredMatch[1]) : 0;
    const width = Math.max(root.scrollWidth, body?.scrollWidth || 0, declaredW);
    const viewport = Math.min(root.clientWidth || window.innerWidth, window.screen?.width || window.innerWidth);
    if (rTf) root.style.setProperty('transform', rTf, rPr); else root.style.removeProperty('transform');
    if (body) { if (bTf) body.style.setProperty('transform', bTf, bPr); else body.style.removeProperty('transform'); }
    const ratio = width > 0 ? Math.min(viewport / width, 1) : 1;
    return ratio >= 0.99 ? 1 : Math.max(${BrowserZoomRange.minimum}, ratio);
  })();
  """;

  /// Construye un `UserScript` temprano (`AT_DOCUMENT_START`) solo en el marco principal.
  static UserScript buildUserScript(String source) => UserScript(
    groupName: viewportGroup,
    source: source,
    injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
    forMainFrameOnly: true,
  );
}
