// QUÉ: concentra las mutaciones y recursos del coordinador de ventanas.
// CÓMO: actúa sobre Riverpod y el registro nativo sin construir widgets.
// POR QUÉ: la vista principal queda pequeña y cada pestaña conserva identidad.

part of 'browser_window_widget.dart';

extension _BrowserWindowActions on _BrowserWindowWidgetState {
  /// Clave local estable por pestaña. La sesión nativa persiste en [BrowserWebViewRegistry]
  /// con identidad constante para evitar recrear la vista al alternar entre foco y carrusel.
  Key _instanceKeyFor(String tabId) =>
      ValueKey<String>('browser-instance-tab-$tabId');

  void _mutate(VoidCallback change) {
    if (mounted) setState(change);
  }

  // Limpia solo recursos de pestañas eliminadas (WebViews y telemetría DevTools).
  void _reconcileTabs(BrowserTabState state) {
    final ids = state.tabs.map((tab) => tab.id).toSet();
    ref.read(browserWebViewRegistryProvider).removeMissing(ids);
    ref.read(browserDevToolsTelemetryProvider).removeMissing(ids);
    _minimizedWindowIds.removeWhere((id) => !ids.contains(id));
    if (!ids.contains(_maximizedWindowId)) _maximizedWindowId = null;
  }

  /// Prepara la dirección antes de abrirla en la pestaña y publicar su estado.
  Future<void> _onUrlSubmit(String input, [String? tabId]) async {
    final resolved = BrowserNavigationPrivacy.prepareAddress(
      BrowserUrlResolver.resolveUrl(input),
      ref.read(browserPrivacyShieldProvider),
    );
    final url = BrowserWebkitBridge.required
        ? BrowserSystemWebSession.initialYouTubeAddress(resolved)
        : resolved;
    final state = ref.read(browserTabProvider);
    final id = tabId ?? state.activeTab.id;
    final uri = Uri.tryParse(url);
    if (uri != null && BrowserSystemWebSession.isYouTubeSignIn(uri)) {
      final source = state.tabs.where((tab) => tab.id == id).firstOrNull;
      BrowserSystemSessionNotice.offerYouTube(
        context,
        Uri.tryParse(source?.url ?? ''),
      );
      return;
    }
    if (uri != null && BrowserSystemWebSession.isGoogleAccountService(uri)) {
      unawaited(BrowserSystemSessionNotice.open(context, uri));
      return;
    }
    final current = state.tabs.where((tab) => tab.id == id).firstOrNull;
    if (current == null) return;
    final controller = ref.read(browserWebViewRegistryProvider).controllerFor(id);
    ref.read(browserTabProvider.notifier).updateTabById(
      id,
      url: url,
      isLoading: true,
      progress: 0.1,
      clearError: true,
    );
    // Las URL nuevas las carga la instancia al recibir el estado actualizado.
    if (current.url == url) await controller?.reload();
  }

  /// Cierra la vista y evita reutilizar una sesión aislada en la página de inicio.
  void _closeTab(String tabId) {
    final state = ref.read(browserTabProvider);
    final registry = ref.read(browserWebViewRegistryProvider);
    _minimizedWindowIds.remove(tabId);
    if (_maximizedWindowId == tabId) _maximizedWindowId = null;
    ref.read(browserPrivacyShieldProvider.notifier).resetTabCount(tabId);
    ref.read(browserDevToolsTelemetryProvider).removeTab(tabId);
    final replace = state.tabs.length > 1 || state.activeTab.hasIsolatedProfile;
    if (!replace) unawaited(registry.resumeTab(tabId));
    ref.read(browserTabProvider.notifier).closeTab(tabId);
  }

  void _setMode(BrowserDisplayMode mode) {
    if (mode == BrowserDisplayMode.carousel3D ||
        mode == BrowserDisplayMode.verticalStack) {
      _snapActive();
    }
    if (mode == BrowserDisplayMode.splitView &&
        ref.read(browserTabProvider).tabs.length < 2) {
      ref.read(browserTabProvider.notifier).addTab();
    }
    _mutate(() {
      _displayMode = mode;
      if (mode == BrowserDisplayMode.focused ||
          mode == BrowserDisplayMode.splitView) {
        final id = ref.read(browserTabProvider).activeTabId;
        _minimizedWindowIds.remove(id);
        ref.read(browserWebViewRegistryProvider).resumeTab(id);
      }
    });
  }

  void _selectTab(String id, {bool focus = false}) {
    final inCarousel = !focus && _displayMode == BrowserDisplayMode.carousel3D;
    if (!inCarousel) {
      if (ref.read(browserTabProvider).activeTabId != id) _snapActive();
      ref.read(browserWebViewRegistryProvider).resumeTab(id);
      _minimizedWindowIds.remove(id);
    }
    ref.read(browserTabProvider.notifier).selectTab(id);
    if (focus) _setMode(BrowserDisplayMode.focused);
  }

  /// Captura la miniatura de una pestaña viva antes de ocultarla o minimizarla.
  void _snapTab(String id) {
    final registry = ref.read(browserWebViewRegistryProvider);
    final ctrl = registry.controllerFor(id);
    if (ctrl != null) registry.captureThumbnail(id, ctrl);
  }

  /// Captura únicamente la pestaña activa visible (las ocultas en IndexedStack tienen tamaño 0).
  void _snapActive() {
    final tabState = ref.read(browserTabProvider);
    final registry = ref.read(browserWebViewRegistryProvider);
    final curCtrl = registry.controllerFor(tabState.activeTabId);
    if (curCtrl != null) registry.captureThumbnail(tabState.activeTabId, curCtrl);
  }

  void _toggleMinimize(String id) {
    if (!_minimizedWindowIds.contains(id)) _snapTab(id);
    _mutate(() {
      final registry = ref.read(browserWebViewRegistryProvider);
      if (_minimizedWindowIds.remove(id)) {
        registry.resumeTab(id);
      } else {
        _minimizedWindowIds.add(id);
        registry.pauseTab(id);
        _displayMode = BrowserDisplayMode.verticalStack;
      }
    });
  }

  void _toggleMaximize(String id) => _mutate(() {
    _maximizedWindowId = _maximizedWindowId == id ? null : id;
    _displayMode = BrowserDisplayMode.verticalStack;
    if (_maximizedWindowId != null) {
      ref.read(browserWebViewRegistryProvider).resumeTab(id);
    }
  });

  void _toggleAll(BrowserTabState state) {
    final restore = _minimizedWindowIds.length >= state.tabs.length;
    if (!restore) {
      for (final tab in state.tabs) {
        if (!_minimizedWindowIds.contains(tab.id)) _snapTab(tab.id);
      }
    }
    _mutate(() {
      final registry = ref.read(browserWebViewRegistryProvider);
      if (restore) {
        _minimizedWindowIds.clear();
        for (final tab in state.tabs) {
          registry.resumeTab(tab.id);
        }
      } else {
        _minimizedWindowIds.addAll(state.tabs.map((tab) => tab.id));
        for (final tab in state.tabs) {
          registry.pauseTab(tab.id);
        }
      }
    });
  }

  /// El botón fija la posición del panel y esta vista conserva la pestaña.
  void _openOptionsMenu(BrowserTabModel tab, BuildContext anchor) {
    BrowserOptionsLauncher.show(
      context: context,
      anchor: anchor,
      ref: ref,
      tab: tab,
      isDesktopMode: _isDesktopMode,
      isDarkModeWeb: _isDarkModeWeb,
      onNavigate: (url) => _onUrlSubmit(url, tab.id),
      onZoomChanged: (zoom) {
        if (mounted) {
          ref
              .read(browserTabProvider.notifier)
              .updateTabById(tab.id, zoomLevel: zoom);
        }
      },
      onToggleDesktopMode: () {
        ref
            .read(browserTabProvider.notifier)
            .updateTabById(tab.id, zoomLevel: 1.0);
        _mutate(() => _isDesktopMode = !_isDesktopMode);
      },
      onToggleDarkModeWeb: () =>
          _mutate(() => _isDarkModeWeb = !_isDarkModeWeb),
      onFindInPage: () => _mutate(() => _showFindInPage = true),
    );
  }
}
