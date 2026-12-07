/// QUÉ HACE:
/// Detecta y neutraliza capas `position: fixed` ocultas o desplazadas fuera del
/// viewport cuando la página se escala con `transform: scale(S)`.
///
/// CÓMO FUNCIONA:
/// - Expone `window.__nanoSyncMiniatureHitGuard(active)` para instalar o limpiar la regla
///   CSS `[data-nano-offscreen-fixed="1"] { pointer-events: none !important }` y liberar
///   atributos al volver al 100% de escala.
/// - Expone `window.__nanoNeutralizeGhostFixedAt(x, y)` en O(1) sobre la pila devuelta por
///   `document.elementsFromPoint(x, y)`: si un contenedor `fixed` está oculto (`hidden`,
///   `aria-hidden="true"`, `opacity: 0`, `visibility: hidden`) o trasladado fuera de pantalla
///   (`>= 80%` del alto/ancho del viewport), desactiva sus punteros para que no bloquee toques.
/// - Si el usuario abre legítimamente el panel (ej. cajón de Comentarios en YouTube),
///   `releaseRestoredFixed` detecta su nueva posición visible y restaura sus eventos.
///
/// POR QUÉ EXISTE:
/// Según CSS Transforms Level 1, aplicar `transform` en `<body>` convierte a `<body>` en el
/// containing block de los elementos `position: fixed`. En `m.youtube.com/watch`, los paneles
/// cerrados con `translateY(100vh)` quedan estacionados sobre la lista de canciones recomendadas.
abstract final class BrowserFixedOverlayGuard {
  static const String script = r'''
  (function() {
    if (window.top !== window || window.__nanoFixedOverlayGuardInstalled) return;
    window.__nanoFixedOverlayGuardInstalled = true;

    const styleId = '__nano-miniature-hit-style';
    const flaggedFixed = new Set();

    // Extrae la traslación 2D/3D computada para evaluar si el panel fue enviado fuera de pantalla.
    function transformOffset(cs) {
      const tf = cs.transform;
      if (!tf || tf === 'none') return { tx: 0, ty: 0 };
      if (typeof DOMMatrixReadOnly === 'function') {
        try {
          const m = new DOMMatrixReadOnly(tf);
          return { tx: m.m41 || 0, ty: m.m42 || 0 };
        } catch (_) {}
      }
      const match = tf.match(/^matrix(3d)?\(([^)]+)\)$/);
      if (!match) return { tx: 0, ty: 0 };
      const p = match[2].split(',');
      return match[1]
        ? { tx: parseFloat(p[12]) || 0, ty: parseFloat(p[13]) || 0 }
        : { tx: parseFloat(p[4]) || 0, ty: parseFloat(p[5]) || 0 };
    }

    function isOffscreenFixed(el, cs) {
      if (el.hidden || el.getAttribute('aria-hidden') === 'true' ||
          cs.opacity === '0' || cs.visibility === 'hidden') return true;
      const off = transformOffset(cs);
      const topPos = (parseFloat(cs.top) || 0) + off.ty;
      const isBottomBar =
        Math.abs(parseFloat(cs.bottom) || 0) <= 2 && (el.offsetHeight || 0) <= 110;
      return (!isBottomBar && topPos >= window.innerHeight * 0.8) ||
        off.ty >= window.innerHeight * 0.8 ||
        Math.abs(off.tx) >= window.innerWidth * 0.8;
    }

    function releaseRestoredFixed() {
      for (const el of Array.from(flaggedFixed)) {
        if (!el.isConnected) {
          flaggedFixed.delete(el);
          continue;
        }
        if (!isOffscreenFixed(el, getComputedStyle(el))) {
          el.removeAttribute('data-nano-offscreen-fixed');
          flaggedFixed.delete(el);
        }
      }
    }

    window.__nanoNeutralizeGhostFixedAt = function(x, y) {
      releaseRestoredFixed();
      if (!document.elementsFromPoint) return;
      for (const el of document.elementsFromPoint(x, y)) {
        const cs = getComputedStyle(el);
        if (cs.position === 'fixed' && isOffscreenFixed(el, cs)) {
          el.setAttribute('data-nano-offscreen-fixed', '1');
          flaggedFixed.add(el);
        }
      }
    };

    window.__nanoSyncMiniatureHitGuard = function(active) {
      let style = document.getElementById(styleId);
      if (active) {
        if (!style) {
          style = document.createElement('style');
          style.id = styleId;
          style.textContent =
            '[data-nano-offscreen-fixed="1"], [data-nano-offscreen-fixed="1"] * { pointer-events: none !important; }';
          (document.head || document.documentElement).appendChild(style);
        }
        return;
      }
      if (style) style.remove();
      for (const el of flaggedFixed) el.removeAttribute('data-nano-offscreen-fixed');
      flaggedFixed.clear();
    };
  })();
  ''';
}
