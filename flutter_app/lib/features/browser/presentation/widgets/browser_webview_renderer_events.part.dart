part of 'browser_webview_lifecycle_handler.dart';

/// Traduce la terminación del renderer al estado recuperable de la pestaña.
extension BrowserWebViewRendererEvents on BrowserWebViewLifecycleHandler {
  /// Recupera el estado ante la muerte del proceso render de Chromium (OOM de Android).
  void onRenderProcessGone(InAppWebViewController ctrl, RenderProcessGoneDetail detail) {
    if (!owns(ctrl)) return;
    _invalidateRenderer(detail.didCrash
        ? 'El proceso de la página se cerró inesperadamente.'
        : 'Android liberó el proceso de la página para recuperar memoria.');
    onRenderProcessLost();
  }

  /// WebKit puede recargar sobre la misma vista y conservar el historial nativo.
  void onWebContentProcessDidTerminate(InAppWebViewController ctrl) {
    if (owns(ctrl)) _invalidateRenderer('WebKit cerró la página. Pulsa Reintentar.');
  }

  /// Cancela trabajo de la página terminada y hace visible el reintento.
  void _invalidateRenderer(String message) {
    ++_loadGeneration;
    cancelThumbnail();
    audioHandler.clearSource(tab.id);
    ref.read(browserTabProvider.notifier).updateTabById(
      tab.id, hasError: true, errorMessage: message, isLoading: false, progress: 0,
    );
  }
}
