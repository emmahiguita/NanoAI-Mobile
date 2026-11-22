part of 'browser_focused_window.dart';

/// Opera sobre la sesión vigente desde los controles de la ventana.
extension _BrowserFocusedWindowActions on BrowserFocusedWindow {
  Future<void> _nav(
    BrowserWebViewRegistry r,
    BrowserTabModel t,
    bool fwd,
  ) async {
    final c = r.controllerFor(t.id);
    if (c != null && (fwd ? await c.canGoForward() : await c.canGoBack())) {
      fwd ? await c.goForward() : await c.goBack();
    }
  }

  /// Sincroniza el botón de carga con el controlador que recibió la parada.
  Future<void> _stop(
    WidgetRef ref,
    BrowserWebViewRegistry registry,
    String id,
  ) async {
    final controller = registry.controllerFor(id);
    if (controller == null) return;
    final tabs = ref.read(browserTabProvider.notifier);
    try {
      await controller.stopLoading();
      if (tabs.mounted && identical(registry.controllerFor(id), controller)) {
        tabs.updateTabById(id, isLoading: false, progress: 1);
      }
    } on PlatformException {
      // La vista pudo cerrarse mientras Android procesaba el comando.
    }
  }
}
