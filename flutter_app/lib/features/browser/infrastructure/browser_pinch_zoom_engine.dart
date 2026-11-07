import 'package:flutter/foundation.dart';

import '../domain/browser_zoom_range.dart';
import 'browser_zoom_scripts.dart';

/// Hace que el pellizco de Android y el menú usen la misma escala de página.
class BrowserPinchZoomEngine {
  const BrowserPinchZoomEngine._();

  /// iOS conserva su zoom nativo; el gesto CSS sustituye el piso nativo de Android.
  static bool get usesCssPinch =>
      defaultTargetPlatform == TargetPlatform.android;

  static String get pinchZoomScript =>
      usesCssPinch ? '$_viewportScript\n$_androidGesture' : _viewportScript;

  // Conserva las reglas de ancho y de escala inicial del sitio.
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
    const preserved = viewport.content.split(',').filter(function(value) {
      const key = value.split('=')[0].trim().toLowerCase();
      return key && !['minimum-scale', 'maximum-scale', 'user-scalable'].includes(key);
    });
    const next = preserved.concat([
      'minimum-scale=${BrowserZoomRange.minimum}',
      'maximum-scale=${BrowserZoomRange.maximum}',
      'user-scalable=yes'
    ]).join(', ');
    if (viewport.content !== next) viewport.content = next;
  })();
  ''';

  // Solo actúa con dos toques reales. Se aplica un cambio por cuadro y se
  // notifica la escala una sola vez al terminar el gesto.
  static const _androidGesture = '''
  (function() {
    if (window.top !== window || window.__nanoCssPinchInstalled) return;
    window.__nanoCssPinchInstalled = true;

    let gesture = null;
    let next = null;
    let frame = 0;
    const options = { capture: true, passive: false };
    const distance = (a, b) => Math.hypot(a.clientX - b.clientX, a.clientY - b.clientY);
    const center = (a, b) => [(a.clientX + b.clientX) / 2, (a.clientY + b.clientY) / 2];

    function applyFrame() {
      frame = 0;
      if (!next) return;
      const [requested, x, y] = next;
      next = null;
      const previous = window.__nanoZoomLevel || 1;
      const scrollX = window.scrollX;
      const scrollY = window.scrollY;
      const scale = window.__nanoApplyZoom(requested);
      if (scale !== previous) {
        const ratio = scale / previous;
        window.scrollTo({
          left: (scrollX + x) * ratio - x,
          top: (scrollY + y) * ratio - y,
          behavior: 'instant'
        });
      }
    }

    function finish() {
      if (!gesture) return;
      if (frame) cancelAnimationFrame(frame);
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
      if (!event.isTrusted || event.touches.length < 2) return;
      if (event.touches.length !== 2) {
        finish();
        return;
      }
      const a = event.touches[0], b = event.touches[1];
      gesture = { distance: Math.max(distance(a, b), 1), scale: window.__nanoZoomLevel || 1 };
      if (event.cancelable) event.preventDefault();
    }, options);

    window.addEventListener('touchmove', event => {
      if (!event.isTrusted || !gesture || event.touches.length !== 2) return;
      if (event.cancelable) event.preventDefault();
      const a = event.touches[0], b = event.touches[1];
      next = [gesture.scale * distance(a, b) / gesture.distance, ...center(a, b)];
      if (!frame) frame = requestAnimationFrame(applyFrame);
    }, options);

    window.addEventListener('touchend', event => {
      if (event.isTrusted && event.touches.length < 2) finish();
    }, { passive: true });
    window.addEventListener('touchcancel', event => {
      if (event.isTrusted) finish();
    }, { passive: true });
  })();
  ''';
}
