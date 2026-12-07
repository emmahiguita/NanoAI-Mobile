import 'browser_fixed_overlay_guard.dart';

/// QUÉ HACE:
/// Resuelve con precisión toques simples de un dedo sobre canciones, vídeos, enlaces
/// y botones cuando la página está escalada en modo miniatura (< 100%) o zoom (> 100%).
///
/// CÓMO FUNCIONA:
/// - Coordina con [BrowserFixedOverlayGuard] para apartar paneles `position: fixed` ocultos.
/// - Rastrea `window.__nanoTouchActive`, `lastScrollAt` y cambios de ruta SPA (`yt-navigate-*`,
///   `popstate`) para jamás confundir un desplazamiento o frenado inercial con un clic.
/// - Si tras un toque válido el gestor táctil del sitio (ej. Polymer en `m.youtube.com`)
///   descartó la selección bajo escala CSS, dispara `anchor.click()` y respaldo HTTP(S) seguro.
///
/// POR QUÉ EXISTE:
/// En escalas miniatura reducidas, `TouchAdjustment` de Android o el validador de coordenadas
/// del sitio pueden ignorar el toque sobre tarjetas de música pese a ser visualmente nítidas.
abstract final class BrowserMiniatureTapGuard {
  static const String script =
      '${BrowserFixedOverlayGuard.script}\n$_tapResolverScript';

  static const String _tapResolverScript = r'''
  (function() {
    if (window.top !== window || window.__nanoMiniatureTapGuardInstalled) return;
    window.__nanoMiniatureTapGuardInstalled = true;

    const pendingTimers = new Set();
    let lastScrollAt = 0, navEpoch = 0, touchSequence = 0;
    let activeTap = null, latestTap = null;
    window.__nanoTouchActive = false;

    const strictControlSel = 'button, ytm-menu, ytm-menu-renderer, summary, input, textarea, ' +
      'select, [contenteditable="true"], #movie_player, .html5-video-player';
    const cardSel = 'ytm-video-with-context-renderer, ytm-media-item, ytm-compact-video-renderer, ' +
      'ytm-radio-renderer, ytm-compact-radio-renderer, yt-lockup-view-model, ' +
      'ytm-rich-item-renderer, ytm-shorts-lockup-view-model, ytm-playlist-video-renderer';
    const mediaLinkSel = 'a[href*="/watch"], a[href*="/shorts/"], a[href*="/playlist"]';

    const isZoomed = () => Math.abs((window.__nanoZoomLevel || 1) - 1) > 0.001;
    function scheduleTimer(fn, ms) {
      const id = setTimeout(function() { pendingTimers.delete(id); fn(); }, ms);
      pendingTimers.add(id);
    }

    function pickVisibleTarget(x, y) {
      if (!document.elementsFromPoint) return null;
      for (const el of document.elementsFromPoint(x, y)) {
        if (el.closest && el.closest('[data-nano-offscreen-fixed="1"]')) continue;
        const cs = getComputedStyle(el);
        if (cs.visibility !== 'hidden' && cs.opacity !== '0') return el;
      }
      return null;
    }

    const sameContext = (tap, seq, epoch, url) =>
      touchSequence === seq && navEpoch === epoch && location.href === url &&
      Math.abs(window.scrollX - tap.startScrollX) <= 4 &&
      Math.abs(window.scrollY - tap.startScrollY) <= 4;

    // Activa controles directos o enlaces de música solo si la navegación nativa no ocurrió.
    function resolveTap(tap, x, y) {
      const hit = pickVisibleTarget(x, y);
      if (!hit) return;
      const seq = tap.seq, epoch = navEpoch, startUrl = location.href;
      const parentAnchor = hit.closest('a[href]');
      const card = hit.closest(cardSel);
      const control = hit.closest(strictControlSel) || (!card ? hit.closest('[role="button"]') : null);
      if (control && !parentAnchor) {
        scheduleTimer(function() {
          if (!tap.nativeClicked && sameContext(tap, seq, epoch, startUrl)) {
            try { control.click(); } catch (_) {}
          }
        }, 90);
        return;
      }
      const anchor = parentAnchor ||
        (card ? (card.querySelector(mediaLinkSel) || card.querySelector('a[href]')) : null);
      if (!anchor || !anchor.href) return;
      scheduleTimer(function() {
        if (!sameContext(tap, seq, epoch, startUrl)) return;
        if (tap.nativeClickAnchor !== anchor) { try { anchor.click(); } catch (_) {} }
        scheduleTimer(function() {
          if (!sameContext(tap, seq, epoch, startUrl) || anchor.target === '_blank') return;
          try {
            const u = new URL(anchor.href, location.href);
            if (u.protocol === 'https:' || u.protocol === 'http:') location.assign(u.href);
          } catch (_) {}
        }, 115);
      }, 95);
    }

    window.addEventListener('scroll', () => { lastScrollAt = Date.now(); }, { passive: true, capture: true });
    const bumpNav = () => { navEpoch += 1; };
    for (const ev of ['yt-navigate-start', 'yt-navigate-finish', 'popstate']) {
      window.addEventListener(ev, bumpNav, { passive: true });
    }
    window.addEventListener('pagehide', function() {
      for (const id of pendingTimers) clearTimeout(id);
      pendingTimers.clear();
      activeTap = latestTap = null;
      window.__nanoTouchActive = false;
    }, { passive: true });

    window.addEventListener('touchstart', function(e) {
      window.__nanoTouchActive = e.touches.length > 0;
      touchSequence += 1;
      if (!e.isTrusted || e.touches.length !== 1 || !isZoomed() || Date.now() - lastScrollAt < 130) {
        activeTap = null;
        return;
      }
      const t = e.touches[0];
      window.__nanoNeutralizeGhostFixedAt?.(t.clientX, t.clientY);
      activeTap = latestTap = {
        seq: touchSequence, startX: t.clientX, startY: t.clientY,
        startScrollX: window.scrollX, startScrollY: window.scrollY,
        startTime: Date.now(), endedAt: 0, cancelled: false,
        nativeClicked: false, nativeClickAnchor: null
      };
    }, { capture: true, passive: true });

    window.addEventListener('touchmove', function(e) {
      if (!activeTap || !e.isTrusted) return;
      const t = e.touches[0];
      if (e.touches.length !== 1 || Math.hypot(t.clientX - activeTap.startX, t.clientY - activeTap.startY) > 10) {
        activeTap.cancelled = true;
      }
    }, { capture: true, passive: true });

    window.addEventListener('click', function(e) {
      const tap = activeTap || (latestTap && Date.now() - latestTap.endedAt < 350 ? latestTap : null);
      if (!tap) return;
      tap.nativeClicked = true;
      tap.nativeClickAnchor = e.target?.closest ? e.target.closest('a[href]') : null;
    }, { capture: true, passive: true });

    window.addEventListener('touchend', function(e) {
      window.__nanoTouchActive = e.touches.length > 0;
      const tap = activeTap;
      activeTap = null;
      if (!tap || !e.isTrusted || tap.cancelled || Date.now() - tap.startTime >= 550) return;
      if (Math.abs(window.scrollX - tap.startScrollX) > 4 ||
          Math.abs(window.scrollY - tap.startScrollY) > 4) return;
      const t = e.changedTouches && e.changedTouches[0];
      if (!t) return;
      tap.endedAt = Date.now();
      resolveTap(tap, t.clientX, t.clientY);
    }, { capture: true, passive: true });

    window.addEventListener('touchcancel', function(e) {
      window.__nanoTouchActive = e.touches.length > 0;
      activeTap = null;
    }, { capture: true, passive: true });
  })();
  ''';
}
