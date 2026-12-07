// browser_webview_registry_thumbnails.part.dart — Captura y caché LRU de miniaturas de pestañas.
//
// QUÉ HACE:
// Captura capturas JPEG de pestañas vivas para el carrusel 3D y la cuadrícula de ventanas,
// validando que la imagen no esté corrupta ni vacía antes de almacenarla en memoria.
//
// CÓMO FUNCIONA:
// Usa `BrowserThumbnailValidator.isUsable` y recorta `_tabScreenshots` al límite del tier RAM.
//
// POR QUÉ EXISTE:
// Separa la gestión de miniaturas por SRP y mantiene `browser_webview_registry.dart` < 199 líneas.

part of 'browser_webview_registry.dart';

extension BrowserWebViewRegistryThumbnails on BrowserWebViewRegistry {
  /// Comparte la captura entre navegación y carrusel, con una sola por pestaña.
  /// Descarta resultados de documentos invalidados o controladores retirados.
  Future<void> captureThumbnail(
    String tabId,
    InAppWebViewController controller, {
    bool Function()? isCurrent,
  }) async {
    final tier = NanoDevicePerformanceTier.instance;
    if (tier.maxCachedTabThumbnails <= 0 ||
        !identical(_controllers[tabId], controller) ||
        !_capturingThumbnails.add(tabId)) {
      return;
    }
    try {
      final bytes = await controller.takeScreenshot(
        screenshotConfiguration: ScreenshotConfiguration(
          compressFormat: CompressFormat.JPEG,
          quality: tier.isLowRam ? 70 : 80,
          snapshotWidth: tier.browserThumbnailWidth,
        ),
      );
      if (bytes != null &&
          identical(_controllers[tabId], controller) &&
          (isCurrent?.call() ?? true) &&
          await BrowserThumbnailValidator.isUsable(bytes) &&
          !_disposed &&
          identical(_controllers[tabId], controller) &&
          (isCurrent?.call() ?? true)) {
        _tabScreenshots.remove(tabId);
        _tabScreenshots[tabId] = bytes;
        while (_tabScreenshots.length > tier.maxCachedTabThumbnails) {
          _tabScreenshots.remove(_tabScreenshots.keys.first);
        }
        thumbnailRevision.value++;
      }
    } catch (_) {
      // La vista puede cerrarse antes de que el motor nativo termine la captura.
    } finally {
      _capturingThumbnails.remove(tabId);
    }
  }
}
