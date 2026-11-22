import 'package:flutter/foundation.dart';

import '../domain/browser_zoom_range.dart';
import 'browser_zoom_scripts.dart';

/// Hace que el pellizco de Android y el menú usen la misma escala de página.
class BrowserPinchZoomEngine {
  const BrowserPinchZoomEngine._();

  /// Activa el gesto CSS unificado en Android e iOS para permitir zoom libre (5%–500%)
  /// sincronizado con el menú y la insignia de escala.
  static bool get usesCssPinch =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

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
    let nextScale = 0;
    let focusX = 0;
    let focusY = 0;
    let frame = 0;
    const options = { capture: true, passive: false };
    const distance = (a, b) => Math.hypot(a.clientX - b.clientX, a.clientY - b.clientY);

    // Descarta cambios sin efecto antes de leer scroll o invalidar el layout.
    function applyFrame() {
      frame = 0;
      const scale = nextScale;
      nextScale = 0;
      const previous = window.__nanoZoomLevel || 1;
      if (!scale || scale === previous) return;
      const scrollX = window.scrollX;
      const scrollY = window.scrollY;
      window.__nanoApplyZoom(scale);
      const ratio = scale / previous;
      window.scrollTo({
        left: (scrollX + focusX) * ratio - focusX,
        top: (scrollY + focusY) * ratio - focusY,
        behavior: 'instant'
      });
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

    // Conserva solo la última muestra del cuadro, sin crear arrays por evento.
    window.addEventListener('touchmove', event => {
      if (!event.isTrusted || !gesture || event.touches.length !== 2) return;
      if (event.cancelable) event.preventDefault();
      const a = event.touches[0], b = event.touches[1];
      const requested = gesture.scale * distance(a, b) / gesture.distance;
      nextScale = Math.max(${BrowserZoomRange.minimum}, Math.min(${BrowserZoomRange.maximum}, requested || 1));
      focusX = (a.clientX + b.clientX) / 2;
      focusY = (a.clientY + b.clientY) / 2;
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
