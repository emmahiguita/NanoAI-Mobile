part of 'single_browser_instance_widget.dart';

/// Gestiona controlador, montaje perezoso, recuperación tras expulsión LRU/renderer y orientación.
mixin _BrowserInstanceLifecycle
    on ConsumerState<SingleBrowserInstanceWidget>, _BrowserInstancePromptState {
  Orientation? _lastOrientation;
  late BrowserWebViewLifecycleHandler _handler;
  late BrowserWebIdentityCoordinator _identity;
  int _webViewGeneration = 0;
  bool _recoveringRenderer = false;
  bool _hasBeenActivated = false;
  bool _evictedSuspended = false;

  BrowserWebViewRegistry get _registry =>
      ref.read(browserWebViewRegistryProvider);
  BrowserTabNotifier get _tabs => ref.read(browserTabProvider.notifier);

  /// Monta el WebView solo cuando la pestaña se activa o es visible (evita vistas muertas).
  bool get _shouldMountWebView =>
      !_evictedSuspended &&
      (_hasBeenActivated ||
          widget.isCurrentActive ||
          (widget.showCardHeader && !widget.isMinimized));

  /// Pausa si la pestaña está oculta sin audio activo.
  bool get _shouldPause =>
      (widget.isMinimized || !widget.isCurrentActive) &&
      !(_registry.isTabMediaActive?.call(widget.tab.id) ?? false);

  bool _wasPaused(SingleBrowserInstanceWidget oldWidget) =>
      (oldWidget.isMinimized || !oldWidget.isCurrentActive) &&
      !(_registry.isTabMediaActive?.call(oldWidget.tab.id) ?? false);

  /// Crea coordinación de callbacks y suscribe monitores de renderer y expulsión LRU.
  @override
  void initState() {
    super.initState();
    final registry = _registry;
    final tabId = widget.tab.id;
    _hasBeenActivated =
        widget.isCurrentActive ||
        registry.isInitialized(tabId) ||
        (widget.showCardHeader && !widget.isMinimized);
    _evictedSuspended = !widget.isCurrentActive && registry.isEvicted(tabId);
    registry.registerEvictionListener(tabId, _onTabEvicted);
    _identity = BrowserWebIdentityCoordinator(
      isAlive: () => mounted, userDesktopMode: () => widget.isDesktopMode,
    );
    _handler = BrowserWebViewLifecycleHandler(
      getContext: () => context, ref: ref, tab: widget.tab, identity: _identity,
      isDarkModeWeb: widget.isDarkModeWeb, currentZoom: widget.currentZoom,
      onPageZoomChanged: _triggerZoomBadge, isAlive: () => mounted,
      onPromptSaveCredential: _showCredentialPrompt,
      onRenderProcessLost: () => unawaited(_recoverRenderer(registry, tabId)),
      onControllerCreated: widget.onControllerCreated,
      onExternalPrompt: widget.onExternalPrompt,
    );
    BrowserRendererMonitor.instance.registerTabListener(tabId, (event) {
      if (!mounted || widget.tab.id != event.tabId) return;
      _tabs.updateTabById(event.tabId, isRendererUnresponsive: event.isUnresponsive);
    });
  }

  /// Desmonta limpiamente el PlatformView cuando LRU expulsa la pestaña en segundo plano.
  void _onTabEvicted() {
    if (!mounted) return;
    _handler.cancelThumbnail();
    setState(() { _evictedSuspended = true; _webViewGeneration++; });
  }

  void _unregisterEviction() =>
      _registry.unregisterEvictionListener(widget.tab.id, _onTabEvicted);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final orientation = MediaQuery.orientationOf(context);
    if (_lastOrientation != null && _lastOrientation != orientation) {
      final controller = _registry.controllerFor(widget.tab.id);
      if (controller != null) {
        controller.evaluateJavascript(
          source: 'window.dispatchEvent(new Event("resize"));',
        );
        if (!_shouldPause) controller.resume();
      }
    }
    _lastOrientation = orientation;
  }

  /// Reactiva pestañas perezosas/expulsadas al volver a foco y sincroniza cambios de URL/modo.
  @override
  void didUpdateWidget(covariant SingleBrowserInstanceWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wantsVisible =
        widget.isCurrentActive || (widget.showCardHeader && !widget.isMinimized);
    final selected = widget.isCurrentActive && !oldWidget.isCurrentActive;
    if ((wantsVisible && !_hasBeenActivated) ||
        (selected && _evictedSuspended)) {
      _hasBeenActivated = true;
      if (_evictedSuspended) {
        _evictedSuspended = false;
        _webViewGeneration++;
      }
    }
    final controller = _registry.controllerFor(widget.tab.id);
    if (_wasPaused(oldWidget) != _shouldPause) {
      _shouldPause ? _registry.pauseTab(widget.tab.id) : _registry.resumeTab(widget.tab.id);
    }
    _handler
      ..tab = widget.tab
      ..isDarkModeWeb = widget.isDarkModeWeb
      ..currentZoom = widget.currentZoom;
    final urlChanged =
        !_BrowserInstanceNavigation.areUrlsEquivalent(widget.tab.url, oldWidget.tab.url);
    final notReported =
        !_BrowserInstanceNavigation.areUrlsEquivalent(widget.tab.url, _handler.reportedUrl);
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
        final target = widget.tab.hasIsolatedProfile ? address :
            GoogleSessionCookieBridge.prepareGoogleUrl(
              address, activeEmail: ref.read(googleAccountProvider).email.trim(),
            );
        controller?.loadUrl(urlRequest: URLRequest(url: WebUri(target)));
      }
    }
    if (widget.tab.zoomLevel != oldWidget.tab.zoomLevel) {
      controller?.evaluateJavascript(source: BrowserScripts.setZoomLevelScript(widget.tab.zoomLevel));
    }
    if (widget.isDarkModeWeb != oldWidget.isDarkModeWeb) {
      controller?.evaluateJavascript(source: BrowserScripts.setDarkModeWebScript(widget.isDarkModeWeb));
    }
    final oldDesktop = BrowserSiteProfile.usesDesktop(
      url: oldWidget.tab.url, userDesktopMode: oldWidget.isDesktopMode,
    );
    if (oldDesktop != _identity.usesDesktop(widget.tab.url) && controller != null) {
      unawaited(_identity.applyPreference(controller, widget.tab.url));
    }
  }

  void _restartUnresponsiveRenderer() {
    final tabId = widget.tab.id;
    _tabs.updateTabById(tabId, isRendererUnresponsive: false, clearError: true);
    unawaited(
      BrowserRendererMonitor.instance.terminateRenderer(tabId).whenComplete(() {
        if (mounted) unawaited(_recoverRenderer(_registry, tabId));
      }),
    );
  }

  Future<void> _recoverRenderer(BrowserWebViewRegistry registry, String tabId) async {
    if (_recoveringRenderer) return;
    _recoveringRenderer = true;
    _handler.cancelThumbnail();
    try {
      await registry.removeTab(tabId);
      if (!mounted || widget.tab.id != tabId) return;
      _tabs.updateTabById(tabId, isRendererUnresponsive: false);
      setState(() {
        _evictedSuspended = false;
        _hasBeenActivated = true;
        _webViewGeneration++;
      });
    } finally {
      _recoveringRenderer = false;
    }
  }

  void _updateProgress(int progress) {
    if (!mounted) return;
    // Evita reconstruir toda la barra y el IndexedStack de pestañas en cada 1% de carga.
    final prevPct = (widget.tab.progress * 100).round();
    final nextLoading = progress < 100;
    if (nextLoading == widget.tab.isLoading &&
        progress != 0 &&
        progress != 100 &&
        (progress - prevPct).abs() < 8) {
      return;
    }
    _tabs.updateTabById(
      widget.tab.id,
      progress: progress / 100,
      isLoading: nextLoading,
    );
  }

  void _updateTitle(String? title) {
    if (!mounted || title?.isNotEmpty != true) return;
    _tabs.updateTabById(widget.tab.id, title: title);
  }
}
