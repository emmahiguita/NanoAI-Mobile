part of 'single_browser_instance_widget.dart';

/// Acciones de recarga, reintento, historial y comparación de URLs de la instancia.
extension _BrowserInstanceNavigation on _BrowserInstanceLifecycle {
  static bool areUrlsEquivalent(String? a, String? b) {
    final s1 = a?.trim(), s2 = b?.trim();
    if (s1 == s2) return true;
    if (s1 == null || s2 == null) return false;
    final u1 = Uri.tryParse(s1), u2 = Uri.tryParse(s2);
    if (u1 == null || u2 == null) return false;
    if (u1 == u2) return true;
    final q1 = Map<String, String>.from(u1.queryParameters)..remove('authuser');
    final q2 = Map<String, String>.from(u2.queryParameters)..remove('authuser');
    return u1.replace(queryParameters: q1) == u2.replace(queryParameters: q2);
  }

  /// Reintenta la dirección solicitada, recreando la vista si fue expulsada o murió el renderer.
  void _retryPage() {
    final controller = _registry.controllerFor(widget.tab.id);
    if (controller == null) {
      unawaited(_recoverRenderer(_registry, widget.tab.id));
      return;
    }
    final target = Uri.tryParse(widget.tab.url);
    final alternate = BrowserWebkitBridge.required
        ? BrowserSystemWebSession.alternateYouTubeAddress(target)
        : null;
    _tabs.updateTabById(
      widget.tab.id,
      clearError: true,
      isRendererUnresponsive: false,
      isLoading: true,
      progress: 0.1,
    );
    final address = alternate ?? target;
    if (address == null) return;
    unawaited(controller.loadUrl(urlRequest: URLRequest(url: WebUri.uri(address))));
  }

  /// Recarga la pestaña activa o la reconstruye si su WebView fue expulsado por LRU.
  void _reload() {
    final ctrl = _registry.controllerFor(widget.tab.id);
    if (ctrl == null) {
      unawaited(_recoverRenderer(_registry, widget.tab.id));
      return;
    }
    ctrl.reload();
  }

  /// Retrocede o avanza solo cuando el historial nativo tiene un destino.
  Future<void> _stepHistory({required bool forward}) async {
    final controller = _registry.controllerFor(widget.tab.id);
    if (controller == null) return;
    final canMove = forward
        ? await controller.canGoForward()
        : await controller.canGoBack();
    if (!canMove) return;
    await (forward ? controller.goForward() : controller.goBack());
  }

  Future<void> _goBack() => _stepHistory(forward: false);
  Future<void> _goForward() => _stepHistory(forward: true);
}
