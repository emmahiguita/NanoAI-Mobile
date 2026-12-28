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
    if (mode == BrowserDisplayMode.carousel3D) _snapActive();
    _mutate(() {
      _displayMode = mode;
      if (mode == BrowserDisplayMode.focused) {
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

  /// Captura únicamente la pestaña activa visible (las ocultas en IndexedStack tienen tamaño 0).
  void _snapActive() {
    final tabState = ref.read(browserTabProvider);
    final registry = ref.read(browserWebViewRegistryProvider);
    final curCtrl = registry.controllerFor(tabState.activeTabId);
    if (curCtrl != null) registry.captureThumbnail(tabState.activeTabId, curCtrl);
  }

  void _toggleMinimize(String id) => _setMode(BrowserDisplayMode.carousel3D);

  void _toggleMaximize(String id) => _setMode(BrowserDisplayMode.focused);

  /// Hidrata las preferencias persistentes de Modo Escritorio y Modo Oscuro Web.
  Future<void> _loadDisplayPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final savedDesktop = prefs.getBool(_BrowserWindowWidgetState._desktopPrefKey);
      final savedDark = prefs.getBool(_BrowserWindowWidgetState._darkWebPrefKey);
      if (savedDesktop != null || savedDark != null) {
        _mutate(() {
          if (savedDesktop != null) _isDesktopMode = savedDesktop;
          if (savedDark != null) _isDarkModeWeb = savedDark;
        });
      }
    } catch (_) {}
  }

  /// Alterna y persiste Modo Escritorio para conservar la preferencia entre reinicios.
  void _toggleDesktopModePref() {
    final next = !_isDesktopMode;
    _mutate(() => _isDesktopMode = next);
    unawaited(SharedPreferences.getInstance().then(
      (p) => p.setBool(_BrowserWindowWidgetState._desktopPrefKey, next),
    ));
  }

  /// Alterna y persiste Modo Oscuro Web para conservar la preferencia entre reinicios.
  void _toggleDarkModeWebPref() {
    final next = !_isDarkModeWeb;
    _mutate(() => _isDarkModeWeb = next);
    unawaited(SharedPreferences.getInstance().then(
      (p) => p.setBool(_BrowserWindowWidgetState._darkWebPrefKey, next),
    ));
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
        _toggleDesktopModePref();
      },
      onToggleDarkModeWeb: _toggleDarkModeWebPref,
      onFindInPage: () => _mutate(() => _showFindInPage = true),
    );
  }
}
