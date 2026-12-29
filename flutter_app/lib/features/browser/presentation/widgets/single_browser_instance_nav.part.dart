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

  /// Retrocede o avanza en el historial nativo con respaldo SPA y tolerancia a fallos IPC.
  Future<void> _stepHistory({required bool forward}) async {
    final controller = _registry.controllerFor(widget.tab.id);
    if (controller == null) return;
    try {
      final canMove = forward
          ? await controller.canGoForward()
          : await controller.canGoBack();
      if (canMove) {
        if (widget.tab.hasError) {
          _tabs.updateTabById(widget.tab.id, clearError: true);
        }
        await (forward ? controller.goForward() : controller.goBack());
        return;
      }
      if (!forward) {
        final spaMoved = await controller.evaluateJavascript(
          source: 'window.history.length > 1 ? (window.history.back(), true) : false',
        );
        if (spaMoved == true && widget.tab.hasError) {
          _tabs.updateTabById(widget.tab.id, clearError: true);
        }
      }
    } catch (_) {}
  }

  Future<void> _goBack() => _stepHistory(forward: false);
  Future<void> _goForward() => _stepHistory(forward: true);

  /// Sincroniza cambios reactivos de URL, modo mosaico, escala, tema oscuro e identidad desktop.
  void _syncUrlAndAppearance(
    SingleBrowserInstanceWidget oldWidget,
    InAppWebViewController? controller,
    bool wantsVisible,
  ) {
    final urlChanged = !areUrlsEquivalent(widget.tab.url, oldWidget.tab.url);
    final notReported = !areUrlsEquivalent(widget.tab.url, _handler.reportedUrl);
    if (urlChanged && notReported) {
      if (controller == null && wantsVisible && !_recoveringRenderer) {
        _evictedSuspended = false;
        _hasBeenActivated = true;
        _webViewGeneration++;
      } else {
        final address = BrowserNavigationPrivacy.prepareAddress(
          widget.tab.url,
          ref.read(browserPrivacyShieldProvider),
        );
        final target = widget.tab.hasIsolatedProfile
            ? address
            : GoogleSessionCookieBridge.prepareGoogleUrl(
                address,
                activeEmail: ref.read(googleAccountProvider).email.trim(),
              );
        controller?.loadUrl(urlRequest: URLRequest(url: WebUri(target)));
      }
    }
    if (widget.tab.isGridView != oldWidget.tab.isGridView && controller != null) {
      if (BrowserWebkitBridge.required) {
        unawaited(
          BrowserWebkitBridge.applyGridMode(
            controller,
            enabled: widget.tab.isGridView,
            scale: widget.currentZoom,
          ),
        );
      } else {
        controller.evaluateJavascript(
          source: BrowserZoomScripts.setGridModeScript(widget.tab.isGridView),
        );
      }
    }
    if (widget.currentZoom != oldWidget.currentZoom && controller != null) {
      if (BrowserWebkitBridge.required) {
        unawaited(
          BrowserWebkitBridge.applyPageZoom(controller, widget.currentZoom),
        );
      } else {
        controller.evaluateJavascript(
          source: BrowserScripts.setZoomLevelScript(widget.currentZoom),
        );
      }
    }
    if (widget.isDarkModeWeb != oldWidget.isDarkModeWeb) {
      controller?.evaluateJavascript(
        source: BrowserScripts.setDarkModeWebScript(widget.isDarkModeWeb),
      );
    }
    final oldDesktop = BrowserSiteProfile.usesDesktop(
      url: oldWidget.tab.url,
      userDesktopMode: oldWidget.isDesktopMode,
    );
    if (oldDesktop != _identity.usesDesktop(widget.tab.url) &&
        controller != null) {
      unawaited(_identity.applyPreference(controller, widget.tab.url));
    }
  }
}
