import 'package:flutter/foundation.dart';

import '../domain/browser_zoom_range.dart';
import 'browser_miniature_tap_guard.dart';
import 'browser_zoom_scripts.dart';

/// QUÉ HACE:
/// Coordina el pellizco multitáctil (5%–500%) con el selector de zoom sin bloquear
/// el scroll nativo de 1 dedo en el hilo compositor de Chromium/WebKit.
///
/// CÓMO FUNCIONA:
/// - Registra `touchstart` como `{ capture: true, passive: true }` para que el desplazamiento
///   vertical/horizontal de un solo dedo corra a 90/120 Hz en C++ sin esperar al hilo JS.
/// - Solo adjunta `touchmove` con `{ capture: true, passive: false }` mientras existen
///   exactamente 2 dedos activos en pantalla, retirándolo en `finish()` al concluir el gesto.
///
/// POR QUÉ EXISTE:
/// Un listener permanente `touchmove { passive: false }` en `window` obliga a Chromium a
/// bloquear cada fotograma de scroll en el hilo principal de JS (jank en YouTube móvil/desktop).
class BrowserPinchZoomEngine {
  const BrowserPinchZoomEngine._();

  /// En iOS WKWebView gestiona pinch-to-zoom nativo en UIKit; el motor CSS aplica solo en Android.
  static bool get usesCssPinch =>
      defaultTargetPlatform == TargetPlatform.android;

  static String get pinchZoomScript => usesCssPinch
      ? '$_viewportScript\n$_androidGesture\n${BrowserMiniatureTapGuard.script}'
      : '';

  static const _viewportScript =
      '''
  ${BrowserZoomScripts.installZoomScript}
  (function() {
    const head = document.head;
    if (!head) return;
    let viewport = head.querySelector('meta[name="viewport"]');
    if (!viewport) {
      viewport = document.createElement('meta');
      viewport.name = 'viewport';
      viewport.content = 'width=device-width, initial-scale=1';
      head.appendChild(viewport);
    }
    const hasDesktopWidth = new RegExp('width\\\\s*=\\\\s*\\\\d+', 'i').test(viewport.content);
    if (hasDesktopWidth) return;
    const preserved = viewport.content.split(',').filter(function(value) {
      const key = value.split('=')[0].trim().toLowerCase();
      return key && !['initial-scale', 'minimum-scale', 'maximum-scale', 'user-scalable', 'interactive-widget'].includes(key);
    });
    const next = preserved.concat([
      'initial-scale=1',
      'minimum-scale=1',
      'maximum-scale=1',
      'user-scalable=no',
      'interactive-widget=resizes-content'
    ]).join(', ');
    if (viewport.content !== next) viewport.content = next;
  })();
  ''';

  static const _androidGesture = '''
  (function() {
    if (window.top !== window || window.__nanoCssPinchInstalled) return;
    window.__nanoCssPinchInstalled = true;

    let gesture = null;
    let nextScale = 0, focusX = 0, focusY = 0, frame = 0;
    let moveAttached = false;
    const activeMoveOpts = { capture: true, passive: false };
    const distance = (a, b) => Math.hypot(a.clientX - b.clientX, a.clientY - b.clientY);
    function isDesktopViewport() {
      const vp = document.querySelector('meta[name="viewport"]');
      return !!(vp && new RegExp('\\\\bwidth\\\\s*=\\\\s*\\\\d+', 'i').test(vp.content || ''));
    }

    function applyFrame() {
      frame = 0;
      const scale = nextScale;
      nextScale = 0;
      const previous = window.__nanoZoomLevel || 1;
      if (!scale || scale === previous) return;
      const scrollX = window.scrollX, scrollY = window.scrollY;
      window.__nanoApplyZoom(scale);
      const ratio = scale / previous;
      window.scrollTo({
        left: scale <= 1 ? 0 : Math.max(0, (scrollX + focusX) * ratio - focusX),
        top: Math.max(0, (scrollY + focusY) * ratio - focusY),
        behavior: 'instant'
      });
    }

    function onPinchMove(event) {
      if (!event.isTrusted || !gesture || event.touches.length !== 2) return;
      if (event.cancelable) event.preventDefault();
      const a = event.touches[0], b = event.touches[1];
      const requested = gesture.scale * distance(a, b) / gesture.distance;
      nextScale = Math.max(${BrowserZoomRange.minimum}, Math.min(${BrowserZoomRange.maximum}, requested || 1));
      focusX = (a.clientX + b.clientX) / 2;
      focusY = (a.clientY + b.clientY) / 2;
      if (!frame) frame = requestAnimationFrame(applyFrame);
    }

    function detachMove() {
      if (!moveAttached) return;
      moveAttached = false;
      window.removeEventListener('touchmove', onPinchMove, activeMoveOpts);
    }

    function finish() {
      detachMove();
      if (!gesture) return;
      if (frame) { cancelAnimationFrame(frame); frame = 0; }
      applyFrame();
      const scale = window.__nanoZoomLevel;
      const changed = Math.abs(scale - gesture.scale) > 0.0001;
      gesture = null;
      if (changed && window.flutter_inappwebview?.callHandler) {
        window.flutter_inappwebview.callHandler('nanoPinchZoomEnded', location.href, scale)
          ?.catch(() => {});
      }
    }

    window.addEventListener('touchstart', event => {
      if (!event.isTrusted || event.touches.length < 2 || isDesktopViewport()) return;
      if (event.touches.length !== 2) { finish(); return; }
      const a = event.touches[0], b = event.touches[1];
      gesture = { distance: Math.max(distance(a, b), 1), scale: window.__nanoZoomLevel || 1 };
      if (!moveAttached) {
        moveAttached = true;
        window.addEventListener('touchmove', onPinchMove, activeMoveOpts);
      }
    }, { capture: true, passive: true });

    window.addEventListener('touchend', event => {
      if (event.isTrusted && event.touches.length < 2) finish();
    }, { passive: true });
    window.addEventListener('touchcancel', event => {
      if (event.isTrusted) finish();
    }, { passive: true });
    document.addEventListener('visibilitychange', () => {
      if (document.hidden) finish();
    }, { passive: true });
  })();
  ''';
}
