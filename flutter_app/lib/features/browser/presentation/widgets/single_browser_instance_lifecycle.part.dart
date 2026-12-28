// single_browser_instance_lifecycle.part.dart — Ciclo de vida por pestaña WebView y recuperación.
//
// QUÉ HACE:
// Administra activación perezosa, pausa selectiva sin cortar audio/PiP, rotación de pantalla
// y reconstrucción limpia ante expulsión LRU o caída del proceso renderer de Chromium.
//
// POR QUÉ EXISTE:
// Separa la máquina de estados del ciclo de vida nativo de `SingleBrowserInstanceWidget` (< 199 líneas).

part of 'single_browser_instance_widget.dart';

mixin _BrowserInstanceLifecycle
    on ConsumerState<SingleBrowserInstanceWidget>, _BrowserInstancePromptState {
  Orientation? _lastOrientation;
  late BrowserWebViewLifecycleHandler _handler;
  late BrowserWebIdentityCoordinator _identity;
  late BrowserFullscreenNotifier _fullscreenNotifier;
  late final BrowserWebViewRegistry _cachedRegistry;
  PullToRefreshController? _pullToRefresh;
  int _webViewGeneration = 0;
  bool _recoveringRenderer = false;
  bool _hasBeenActivated = false;
  bool _evictedSuspended = false;

  BrowserWebViewRegistry get _registry => ref.read(browserWebViewRegistryProvider);
  BrowserTabNotifier get _tabs => ref.read(browserTabProvider.notifier);

  /// Monta el WebView solo cuando la pestaña se activa o es visible (evita vistas muertas).
  bool get _shouldMountWebView =>
      !_evictedSuspended &&
      (_hasBeenActivated ||
          widget.isCurrentActive ||
          (widget.showCardHeader && !widget.isMinimized));

  bool _isPausedState({
    required bool minimized,
    required bool active,
    required String id,
  }) => (minimized || !active) && !(_registry.isTabMediaActive?.call(id) ?? false);

  /// Pausa únicamente si la pestaña está oculta y no reproduce audio/video ni está en PiP.
  bool get _shouldPause => _isPausedState(
    minimized: widget.isMinimized,
    active: widget.isCurrentActive,
    id: widget.tab.id,
  );

  @override
  void initState() {
    super.initState();
    final registry = _registry;
    _cachedRegistry = registry;
    final tabId = widget.tab.id;
    _fullscreenNotifier = ref.read(browserFullscreenVideoTabProvider.notifier);
    _pullToRefresh = BrowserPullToRefresh.create(
      initialUrl: widget.tab.url,
      onRefresh: _reload,
    );
    _hasBeenActivated =
        widget.isCurrentActive ||
        registry.isInitialized(tabId) ||
        (widget.showCardHeader && !widget.isMinimized);
    _evictedSuspended = !widget.isCurrentActive && registry.isEvicted(tabId);
    registry.registerEvictionListener(tabId, _onTabEvicted);
    _identity = BrowserWebIdentityCoordinator(
      isAlive: () => mounted,
      userDesktopMode: () => widget.isDesktopMode,
    );
    _handler = BrowserWebViewLifecycleHandler(
      getContext: () => context,
      ref: ref,
      tab: widget.tab,
      identity: _identity,
      isDarkModeWeb: widget.isDarkModeWeb,
      currentZoom: widget.currentZoom,
      onPageZoomChanged: _triggerZoomBadge,
      isAlive: () => mounted,
      registry: registry,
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

  void _onTabEvicted() {
    if (!mounted) return;
    _handler.cancelThumbnail();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _evictedSuspended = true;
        _webViewGeneration++;
      });
    });
  }

  void _unregisterEviction() =>
      _cachedRegistry.unregisterEvictionListener(widget.tab.id, _onTabEvicted);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final orientation = MediaQuery.orientationOf(context);
    if (_lastOrientation != null && _lastOrientation != orientation) {
      // Android WebView ya propaga onSizeChanged nativo al rotar; evitar JS resize
      // sincrónico y controller.resume() redundante previene micro-cortes de audio.
      if (!_shouldPause) {
        unawaited(_registry.resumeIfPaused(widget.tab.id));
      }
    }
    _lastOrientation = orientation;
  }

  @override
  void didUpdateWidget(covariant SingleBrowserInstanceWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wantsVisible = widget.isCurrentActive || (widget.showCardHeader && !widget.isMinimized);
    final selected = widget.isCurrentActive && !oldWidget.isCurrentActive;
    if ((wantsVisible && !_hasBeenActivated) || (selected && _evictedSuspended)) {
      _hasBeenActivated = true;
      if (_evictedSuspended) {
        _evictedSuspended = false;
        _webViewGeneration++;
      }
    }
    final controller = _registry.controllerFor(widget.tab.id);
    final wasPaused = _isPausedState(
      minimized: oldWidget.isMinimized, active: oldWidget.isCurrentActive, id: oldWidget.tab.id,
    );
    if (wasPaused != _shouldPause) {
      _shouldPause ? _registry.pauseTab(widget.tab.id) : _registry.resumeTab(widget.tab.id);
    }
    _handler
      ..tab = widget.tab
      ..isDarkModeWeb = widget.isDarkModeWeb
      ..currentZoom = widget.currentZoom;
    _syncUrlAndAppearance(oldWidget, controller, wantsVisible);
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
      await registry.removeTab(
        tabId,
        hasIsolatedProfile: widget.tab.hasIsolatedProfile,
        profileId: widget.tab.profileId,
      );
      if (!mounted || widget.tab.id != tabId) return;
      _tabs.updateTabById(tabId, isRendererUnresponsive: false);
      setState(() { _evictedSuspended = false; _hasBeenActivated = true; _webViewGeneration++; });
    } finally {
      _recoveringRenderer = false;
    }
  }

  void _updateProgress(int progress) {
    if (!mounted) return;
    final normalized = (progress / 100).clamp(0.0, 1.0);
    _registry.setTabProgress(widget.tab.id, normalized);
    final nextLoading = progress < 100;
    if (!nextLoading) BrowserPullToRefresh.endRefreshing(_pullToRefresh);
    if (nextLoading != widget.tab.isLoading) {
      _tabs.updateTabById(widget.tab.id, progress: normalized, isLoading: nextLoading);
    }
  }

  void _updateTitle(String? title) {
    if (!mounted || title?.isNotEmpty != true) return;
    _tabs.updateTabById(widget.tab.id, title: title);
  }
}
