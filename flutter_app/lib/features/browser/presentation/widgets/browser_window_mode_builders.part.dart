// browser_window_mode_builders.part.dart — Constructores de vistas secundarias del navegador.
// QUÉ HACE: Construye las superficies alternativas de [BrowserWindowWidget] (`splitView` dual
//   y `verticalStack` de tarjetas/cascada 3D) conectando los callbacks de control compartidos.
// CÓMO FUNCIONA: Extiende [_BrowserWindowWidgetState] delegando en [BrowserDualSplitView] y
//   [BrowserWindowStackView] sin duplicar lógica ni alterar los `GlobalObjectKey` nativos.
// POR QUÉ EXISTE: Aplica SRP para mantener `browser_window_widget.dart` bajo `< 199` líneas.

part of 'browser_window_widget.dart';

extension _BrowserWindowModeBuilders on _BrowserWindowWidgetState {
  /// Construye la vista secundaria (`splitView` o `verticalStack`) cuando no está en `focused`.
  Widget? _buildSecondaryDisplayMode(
    BrowserTabState tabState,
    BrowserTabNotifier notifier,
  ) {
    if (_displayMode == BrowserDisplayMode.splitView) {
      return BrowserDualSplitView(
        tabState: tabState,
        isEmbedded: widget.isEmbedded,
        isDesktopMode: _isDesktopMode,
        isDarkModeWeb: _isDarkModeWeb,
        showFindInPage: _showFindInPage,
        ref: ref,
        instanceKeyForTab: _instanceKeyFor,
        onExit: widget.onClose,
        onAddTab: () => notifier.addTab(),
        onCloseFindInPage: () => _mutate(() => _showFindInPage = false),
        onDisplayMode: _setMode,
        onOpenOptions: _openOptionsMenu,
        onToggleMinimize: _toggleMinimize,
        onToggleMaximize: _toggleMaximize,
        onCloseTab: _closeTab,
        onNavigate: (id, u) => _onUrlSubmit(u, id),
      );
    }
    if (_displayMode == BrowserDisplayMode.verticalStack) {
      return BrowserWindowStackView(
        drawerInHeader: !widget.isEmbedded,
        tabState: tabState,
        minimizedWindowIds: _minimizedWindowIds,
        maximizedWindowId: _maximizedWindowId,
        isDesktopMode: _isDesktopMode,
        isDarkModeWeb: _isDarkModeWeb,
        showFindInPage: _showFindInPage,
        scrollController: _scrollController,
        ref: ref,
        instanceKeyForTab: _instanceKeyFor,
        onExit: widget.onClose,
        onToggleAllMinimized: () => _toggleAll(tabState),
        onAddTab: () => notifier.addTab(),
        onOpenCarousel: () => _setMode(BrowserDisplayMode.carousel3D),
        onOpenFocused: () => _setMode(BrowserDisplayMode.focused),
        onOpenSplit: () => _setMode(BrowserDisplayMode.splitView),
        onOpenOptions: _openOptionsMenu,
        onCloseFindInPage: () => _mutate(() => _showFindInPage = false),
        onBackToStack: () => _mutate(() => _maximizedWindowId = null),
        onToggleMinimize: _toggleMinimize,
        onToggleMaximize: _toggleMaximize,
        onCloseTab: _closeTab,
        onNavigate: (id, u) => _onUrlSubmit(u, id),
      );
    }
    return null;
  }
}
