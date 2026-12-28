// browser_webview_resume_guard.dart — Recuperación táctil y de scroll tras volver de reposo.
//
// QUÉ HACE:
// Reanuda el `InAppWebView` activo en Android al regresar desde pantalla apagada o
// segundo plano (`AppLifecycleState.resumed`) sin recargar la página ni cortar el audio.
//
// CÓMO FUNCIONA:
// 1. Aplica debounce (450 ms) para evitar ráfagas IPC en transiciones rápidas de foco.
// 2. Invoca `registry.resumeTab(activeTabId)` (`controller.resume()`) para reactivar el
//    puente táctil/compositor del `PlatformViewWrapper` en Android 15 (Texture Layer).
// 3. Ejecuta un desbloqueo JS O(1) que libera `overflow-y: hidden` o `touch-action: none`
//    residuales en `html`/`body` (respetando `nano-webview-zoom-media-guard`, sin doble scroll).
//
// POR QUÉ EXISTE:
// Con `useHybridComposition: false`, volver de pantalla apagada con audio activo dejaba
// el vídeo sonando pero el scroll/táctil congelado porque la pestaña no estaba en `_pausedTabs`
// y `controller.resume()` nunca se invocaba al reanudar la Activity (< 95 líneas SRP).
library;

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

import '../application/browser_webview_registry.dart';

abstract final class BrowserWebViewResumeGuard {
  static DateTime? _lastRecoveryAt;
  static const _debounce = Duration(milliseconds: 450);

  /// Script O(1) que desbloquea scroll/táctil residual tras reposo sin tocar `<video>` ni zoom.
  static const String _unlockTouchAndScrollJs = r'''
(function() {
  try {
    const html = document.documentElement;
    const body = document.body;
    if (html) {
      const hcs = getComputedStyle(html);
      if (hcs.overflowY === 'hidden') html.style.setProperty('overflow-y', 'visible', 'important');
      if (hcs.touchAction === 'none') html.style.removeProperty('touch-action');
    }
    if (body) {
      const bcs = getComputedStyle(body);
      if (bcs.overflowY === 'hidden') body.style.setProperty('overflow-y', 'visible', 'important');
      if (bcs.touchAction === 'none') body.style.removeProperty('touch-action');
      void body.offsetHeight;
    }
    if (typeof window.__nanoSyncMiniatureHitGuard === 'function' && (window.__nanoZoomLevel || 1) === 1) {
      window.__nanoSyncMiniatureHitGuard(false);
    }
  } catch (_) {}
})();
''';

  /// Recupera input táctil y scroll de la pestaña visible al volver a primer plano (Android e iOS).
  static Future<void> recoverActiveTab({
    required BrowserWebViewRegistry registry,
    required String? activeTabId,
  }) async {
    if (kIsWeb ||
        (!Platform.isAndroid && !Platform.isIOS) ||
        activeTabId == null ||
        activeTabId.isEmpty) {
      return;
    }
    final now = DateTime.now();
    if (_lastRecoveryAt != null && now.difference(_lastRecoveryAt!) < _debounce) {
      return;
    }
    _lastRecoveryAt = now;

    // 1. En Android reanuda siempre la vista activa aunque tuviera audio en background.
    // En iOS `controller.resume()` no está implementado en WKWebView y lanzaría UnimplementedError.
    if (Platform.isAndroid) {
      await registry.resumeTab(activeTabId);
    }

    // 2. Tras un frame de compositor, asegura que el documento no retenga bloqueos de scroll.
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final ctrl = registry.controllerFor(activeTabId);
    if (ctrl == null) return;
    try {
      await ctrl.evaluateJavascript(source: _unlockTouchAndScrollJs);
    } catch (_) {
      // Ignora si el controlador fue desmontado o reciclado durante la transición.
    }
  }
}
