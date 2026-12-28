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

  /// Retrocede o avanza en el historial nativo (con respaldo SPA y limpieza de error).
  /// No sobreescribe `url`/`canGoBack` inmediatamente para evitar carrera con Chromium;
  /// `onUpdateVisitedHistory` y `onLoadStop` sincronizan el estado al completarse.
  Future<void> _nav(
    WidgetRef ref,
    BrowserWebViewRegistry r,
    BrowserTabModel t,
    bool fwd,
  ) async {
    final c = r.controllerFor(t.id);
    if (c == null) return;
    try {
      final canMove = fwd ? await c.canGoForward() : await c.canGoBack();
      if (canMove) {
        if (t.hasError) {
          ref.read(browserTabProvider.notifier).updateTabById(t.id, clearError: true);
        }
        fwd ? await c.goForward() : await c.goBack();
        return;
      }
      if (!fwd) {
        final spaMoved = await c.evaluateJavascript(
          source: 'window.history.length > 1 ? (window.history.back(), true) : false',
        );
        if (spaMoved == true && t.hasError) {
          ref.read(browserTabProvider.notifier).updateTabById(t.id, clearError: true);
        }
      }
    } catch (_) {
      // Ignora PlatformException si el proceso renderer se recreó durante la navegación.
    }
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
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !carousel,
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.96, end: 1.0).animate(anim),
                  child: child,
                ),
              ),
              child: carousel
                  ? ColoredBox(
                      key: const ValueKey('nano_carousel_layer'),
                      color: Theme.of(context).colorScheme.surface,
                      child: _carousel(context, ref),
                    )
                  : const SizedBox.shrink(key: ValueKey('nano_carousel_empty')),
            ),
          ),
        ),
      ],
    );

    // Mantiene `webStack` en posición invariante para evitar reparenting de PlatformViews.
    return BrowserResizableSplit(
      initialPrimaryFraction: (isDevToolsDocked && !carousel) ? 0.42 : 0.5,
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
      onAddTab: onAddTab,
      onCloseTab: onCloseTab,
      onToggleMaximize: onToggleMaximize,
      onToggleMinimize: onToggleMinimize,
      onControllerCreated: registry.attachController,
      onNavigate: (input, [id]) => onNavigate(id ?? tabState.activeTabId, input),
      onExternalPrompt: (url) => BrowserDialogHelper.promptExternalApp(context, url),
    );
  }
}
