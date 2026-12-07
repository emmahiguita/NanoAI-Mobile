/// QUÉ HACE:
/// Sincroniza el margen inferior compensatorio (`margin-bottom`) y la custodia de estilos
/// originales de `<html>` y `<body>` cuando la página se escala en miniatura (`< 100%`).
///
/// CÓMO FUNCIONA:
/// - Expone `window.__nanoZoomHeightSync` con `snapshot`, `restore`, `syncHeight` y `observe`.
/// - Difiere ajustes mientras hay un dedo apoyado (`window.__nanoTouchActive`) O mientras corre
///   la inercia de scroll a 90/120 Hz (`Date.now() - lastScrollAt < 200`), aplicando el ajuste en
///   reposo tras un debounce pasivo de 180 ms para evitar tirones o saltos en feeds infinitos.
///
/// POR QUÉ EXISTE:
/// Desacopla la observación reactiva de altura (`ResizeObserver`) del motor principal de
/// escala en `BrowserZoomScripts` cumpliendo SRP y el límite estricto `< 200` líneas.
abstract final class BrowserMiniatureHeightSync {
  static const String script = r'''
  (function() {
    if (window.__nanoZoomHeightSync) return;
    const root = document.documentElement;
    const rootProps = [
      'overflow-x', 'overflow-y', '-webkit-overflow-scrolling',
      'touch-action', '-webkit-text-size-adjust', 'zoom'
    ];
    const bodyProps = [
      'transform', 'transform-origin', 'width', 'box-sizing',
      'margin-bottom', 'padding-bottom', 'overflow-y', 'touch-action', 'zoom'
    ];
    let savedRoot = null, savedBody = null, trackedBody = null;
    let resizeObserver = null, heightFrame = 0, lastMarginBottom = null;
    let deferredHeight = false, lastScrollAt = 0, scrollIdleTimer = null;

    function saveProps(el, list) {
      const map = {};
      for (const p of list) map[p] = [el.style.getPropertyValue(p), el.style.getPropertyPriority(p)];
      return map;
    }

    function restoreProps(el, list, map) {
      if (!el || !map) return;
      for (const p of list) {
        const entry = map[p];
        if (entry && entry[0]) el.style.setProperty(p, entry[0], entry[1]);
        else el.style.removeProperty(p);
      }
    }

    function clearIdleTimer() {
      if (scrollIdleTimer) { clearTimeout(scrollIdleTimer); scrollIdleTimer = null; }
    }

    function observe(active) {
      if (!active) {
        clearIdleTimer();
        if (resizeObserver) { resizeObserver.disconnect(); resizeObserver = null; }
        if (heightFrame) { cancelAnimationFrame(heightFrame); heightFrame = 0; }
        return;
      }
      if (resizeObserver || typeof ResizeObserver === 'undefined' || !document.body) return;
      resizeObserver = new ResizeObserver(function() {
        if (heightFrame) return;
        heightFrame = requestAnimationFrame(function() {
          heightFrame = 0;
          const s = window.__nanoZoomLevel || 1;
          if (s < 1) syncHeight(s, false);
        });
      });
      resizeObserver.observe(document.body);
    }

    // Temporizador auto-reprogramable: evita recrear setTimeout 90/120 veces por segundo en inercia.
    function schedulePostScrollSync() {
      if (scrollIdleTimer) return;
      const run = function() {
        scrollIdleTimer = null;
        if (!deferredHeight || window.__nanoTouchActive) return;
        const remaining = 180 - (Date.now() - lastScrollAt);
        if (remaining > 12) {
          scrollIdleTimer = setTimeout(run, remaining);
          return;
        }
        flushDeferred();
      };
      scrollIdleTimer = setTimeout(run, 180);
    }

    function syncHeight(scale, force) {
      if (window.__nanoPipForced || document.querySelector('video[data-nano-pip="1"]')) return;
      const body = document.body;
      if (!body || scale >= 1) {
        if (body) body.style.removeProperty('margin-bottom');
        lastMarginBottom = null;
        deferredHeight = false;
        clearIdleTimer();
        return;
      }
      const inMomentumFling = (Date.now() - lastScrollAt) < 200;
      if (!force && (window.__nanoTouchActive || inMomentumFling)) {
        deferredHeight = true;
        if (inMomentumFling) schedulePostScrollSync();
        return;
      }
      deferredHeight = false;
      const boxH = body.offsetHeight || 0;
      const scrollH = Math.max(body.scrollHeight || 0, boxH);
      if (scrollH <= 0) return;
      const nextMargin = Math.min(0, Math.round(scrollH * scale - boxH));
      if (lastMarginBottom !== null && Math.abs(nextMargin - lastMarginBottom) <= 2) return;
      lastMarginBottom = nextMargin;
      body.style.setProperty('margin-bottom', nextMargin + 'px', 'important');
    }

    function flushDeferred() {
      const s = window.__nanoZoomLevel || 1;
      if (s < 1 && !window.__nanoTouchActive) {
        requestAnimationFrame(() => syncHeight(window.__nanoZoomLevel || 1, true));
      }
    }

    window.addEventListener('scroll', function(e) {
      const t = e && e.target;
      if (t && t !== document && t !== window && t !== root && t !== document.body) return;
      lastScrollAt = Date.now();
      if (deferredHeight) schedulePostScrollSync();
    }, { passive: true, capture: true });
    window.addEventListener('touchend', e => { if (!e.touches.length && deferredHeight) schedulePostScrollSync(); }, { passive: true });
    window.addEventListener('touchcancel', () => { if (deferredHeight) schedulePostScrollSync(); }, { passive: true });
    window.addEventListener('yt-navigate-finish', flushDeferred, { passive: true });
    window.addEventListener('popstate', flushDeferred, { passive: true });
    window.addEventListener('pagehide', () => {
      clearIdleTimer();
      if (heightFrame) { cancelAnimationFrame(heightFrame); heightFrame = 0; }
    }, { passive: true });

    window.__nanoZoomHeightSync = {
      getTrackedBody: () => trackedBody,
      resetMarginCache: () => { lastMarginBottom = null; deferredHeight = false; clearIdleTimer(); },
      snapshot(body) {
        if (!savedRoot) savedRoot = saveProps(root, rootProps);
        if (!savedBody || trackedBody !== body) {
          observe(false);
          savedBody = saveProps(body, bodyProps);
          trackedBody = body;
          lastMarginBottom = null;
        }
      },
      restoreBase(body) {
        observe(false);
        restoreProps(root, rootProps, savedRoot);
        restoreProps(body, bodyProps, savedBody);
      },
      restoreAll() {
        observe(false);
        restoreProps(root, rootProps, savedRoot);
        restoreProps(trackedBody || document.body, bodyProps, savedBody);
        savedRoot = savedBody = trackedBody = lastMarginBottom = null;
        deferredHeight = false;
      },
      syncHeight,
      observe
    };
  })();
  ''';
}
