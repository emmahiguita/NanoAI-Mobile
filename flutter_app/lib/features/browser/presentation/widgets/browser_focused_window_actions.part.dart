// browser_focused_window_actions.part.dart — Acciones y composición acoplada DevTools.
// QUÉ HACE: Ejecuta navegación atrás/adelante, parada de carga y ensambla el cuerpo dividido
//   entre el WebView vivo y el panel DevTools acoplado cuando `isDockedOpen` está activo.
// CÓMO FUNCIONA: Usa una `GlobalObjectKey` diferenciada (`emb`/`full`) sobre la pila de pestañas
//   para que abrir o cerrar DevTools nunca desmonte ni recargue el `PlatformView` nativo.
// POR QUÉ EXISTE: Mantiene `browser_focused_window.dart` por debajo de 199 líneas (SRP).

part of 'browser_focused_window.dart';

extension _BrowserFocusedWindowActions on BrowserFocusedWindow {
  /// Minimiza la pestaña multimedia activa pasando a otra pestaña de búsqueda
  /// (o abriendo una nueva de YouTube) sin detener la reproducción en segundo plano.
  void _minimizeMediaTab(WidgetRef ref, BrowserTabModel active) {
    final notifier = ref.read(browserTabProvider.notifier);
    final others = tabState.tabs.where((t) => t.id != active.id).toList();
    if (others.isNotEmpty) {
      onSelectFocusedTab(others.first.id);
      return;
    }
    notifier.addTab(initialUrl: 'https://m.youtube.com');
  }

  /// Retrocede o avanza en el historial nativo consultando el WebView en vivo.
  Future<void> _nav(
    WidgetRef ref,
    BrowserWebViewRegistry r,
    BrowserTabModel t,
    bool fwd,
  ) async {
    final c = r.controllerFor(t.id);
    if (c == null) return;
    final canMove = fwd ? await c.canGoForward() : await c.canGoBack();
    if (!canMove) return;
    fwd ? await c.goForward() : await c.goBack();
    final [url, canBack, canFwd] = await Future.wait([
      c.getUrl(),
      c.canGoBack(),
      c.canGoForward(),
    ]);
    final urlStr = url?.toString();
    ref.read(browserTabProvider.notifier).updateTabById(
      t.id,
      url: (urlStr != null && urlStr.isNotEmpty) ? urlStr : null,
      canGoBack: canBack as bool,
      canGoForward: canFwd as bool,
    );
  }

  /// Detiene la carga activa sincronizando la barra de progreso solo si el controlador sigue vigente.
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
      // La vista nativa pudo cerrarse mientras Android procesaba la orden.
    }
  }

  /// Compone la superficie web y acopla el Inspector DevTools manteniendo estable la pila de pestañas.
  Widget _buildInteractiveBody({
    required BuildContext context,
    required WidgetRef ref,
    required BrowserWebViewRegistry registry,
    required BrowserTabModel active,
    required bool carousel,
    required bool isDevToolsDocked,
  }) {
    final visibleTabId = active.id;
    final webStack = Stack(
      key: ValueKey('nano_focused_webstack_${isEmbedded ? "emb" : "full"}'),
      fit: StackFit.expand,
      children: [
        IndexedStack(
          index: tabState.tabs
              .indexWhere((t) => t.id == visibleTabId)
              .clamp(0, tabState.tabs.isNotEmpty ? tabState.tabs.length - 1 : 0),
          children: [
            for (final tab in tabState.tabs)
              _page(context, ref, tab, isActive: tab.id == visibleTabId),
          ],
        ),
        if (carousel)
          Positioned.fill(
            child: ColoredBox(
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF090D16)
                  : const Color(0xFFF1F5F9),
              child: _carousel(context, ref),
            ),
          ),
      ],
    );

    // Mantiene `webStack` en posición invariante para evitar reparenting de PlatformViews.
    return BrowserResizableSplit(
      initialPrimaryFraction: (isDevToolsDocked && !carousel) ? 0.36 : 0.5,
      left: webStack,
      right: (!isDevToolsDocked || carousel)
          ? null
          : BrowserServiceInspectorSheet(
              tabId: active.id,
              controller: registry.controllerFor(active.id),
              pageUrl: active.url,
              isDocked: true,
            ),
    );
  }

  /// Usa el registro de sesiones también para las miniaturas del carrusel.
  Widget _carousel(BuildContext context, WidgetRef ref) {
    final registry = ref.read(browserWebViewRegistryProvider);
    return Browser3DCarouselView(
      tabs: tabState.tabs,
      activeTabId: tabState.activeTabId,
      currentZoom: tabState.activeTab.zoomLevel,
      isDesktopMode: isDesktopMode,
      isDarkModeWeb: isDarkModeWeb,
      minimizedWindowIds: minimizedWindowIds,
      maximizedWindowId: maximizedWindowId,
      instanceKeyForTab: instanceKeyForTab,
      screenshotProvider: registry.screenshotFor,
      thumbnailListenable: registry.thumbnailRevision,
      onSelectTab: onSelectTab,
      onOpenFocused: () => onDisplayMode(BrowserDisplayMode.focused),
      onCloseTab: onCloseTab,
      onToggleMaximize: onToggleMaximize,
      onToggleMinimize: onToggleMinimize,
      onControllerCreated: registry.attachController,
      onNavigate: (input, [id]) => onNavigate(id ?? tabState.activeTabId, input),
      onExternalPrompt: (url) => BrowserDialogHelper.promptExternalApp(context, url),
    );
  }
}
