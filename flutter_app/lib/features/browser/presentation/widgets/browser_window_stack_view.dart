import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/widgets/nano_viewport_column.dart';
import 'package:nanoai/core/widgets/navigation/nano_drawer_header.dart';
import 'package:nanoai/features/browser/application/browser_tab_notifier.dart';
import 'package:nanoai/features/browser/application/browser_webview_registry.dart';
import 'package:nanoai/features/browser/domain/browser_tab_model.dart';
import 'package:nanoai/features/browser/presentation/widgets/browser_find_in_page_widget.dart';
import 'package:nanoai/features/browser/presentation/widgets/browser_resizable_split.dart';
import 'package:nanoai/features/browser/presentation/widgets/browser_stack_page_factory.dart';
import 'package:nanoai/features/browser/presentation/widgets/browser_window_stack_bar.dart';
import 'package:nanoai/features/browser/presentation/widgets/browser_windows_thumbnail_grid.dart';

/// Vista de pila de ventanas con soporte ergonómico para vertical y horizontal.
///
/// - QUÉ HACE: Organiza las pestañas en lista apilada vertical con scroll o vista adaptada.
/// - CÓMO FUNCIONA: En orientación horizontal móvil (pantallas < 840 dp), enfoca la pestaña
///   activa a ancho completo en lugar de dividir forzadamente la vista en dos mitades
///   inutilizables. La pantalla dividida se reserva para tabletas y pantallas expandidas.
/// - POR QUÉ: Evita cuellos de botella de renderizado GPU y sobrecarga de memoria en móviles.
class BrowserWindowStackView extends StatelessWidget {
  final BrowserTabState tabState;
  final bool drawerInHeader;
  final Set<String> minimizedWindowIds;
  final String? maximizedWindowId;
  final bool isDesktopMode, isDarkModeWeb, showFindInPage;
  final ScrollController scrollController;
  final WidgetRef ref;
  final Key Function(String tabId) instanceKeyForTab;
  final VoidCallback onToggleAllMinimized, onAddTab, onOpenCarousel;
  final VoidCallback onOpenFocused, onOpenSplit, onCloseFindInPage, onBackToStack;
  final VoidCallback? onExit;
  final void Function(BrowserTabModel, BuildContext) onOpenOptions;
  final void Function(String id) onToggleMinimize, onToggleMaximize, onCloseTab;
  final void Function(String tabId, String url) onNavigate;

  const BrowserWindowStackView({
    super.key,
    required this.tabState,
    required this.drawerInHeader,
    required this.minimizedWindowIds,
    required this.maximizedWindowId,
    required this.isDesktopMode,
    required this.isDarkModeWeb,
    required this.showFindInPage,
    required this.scrollController,
    required this.ref,
    required this.instanceKeyForTab,
    required this.onToggleAllMinimized,
    required this.onAddTab,
    required this.onOpenCarousel,
    required this.onOpenFocused,
    required this.onOpenSplit,
    required this.onCloseFindInPage,
    required this.onBackToStack,
    required this.onOpenOptions,
    required this.onToggleMinimize,
    required this.onToggleMaximize,
    required this.onCloseTab,
    required this.onNavigate,
    this.onExit,
  });

  Widget _find(BrowserWebViewRegistry registry, BrowserTabModel tab) =>
      showFindInPage
          ? BrowserFindInPageWidget(
              controller: registry.controllerFor(tab.id),
              onClose: onCloseFindInPage,
            )
          : const SizedBox.shrink();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) =>
            _buildStack(context, constraints.maxWidth),
      );

  Widget _buildStack(BuildContext context, double width) {
    final reg = ref.read(browserWebViewRegistryProvider);
    final activeTab = tabState.activeTab;
    final isLand = MediaQuery.of(context).orientation == Orientation.landscape;
    final tabs = tabState.tabs;
    final pages = BrowserStackPageFactory(
      tabState: tabState,
      minimizedWindowIds: minimizedWindowIds,
      maximizedWindowId: maximizedWindowId,
      isDesktopMode: isDesktopMode,
      isDarkModeWeb: isDarkModeWeb,
      ref: ref,
      instanceKeyForTab: instanceKeyForTab,
      onToggleMinimize: onToggleMinimize,
      onToggleMaximize: onToggleMaximize,
      onCloseTab: onCloseTab,
      onNavigate: onNavigate,
    );

    if (maximizedWindowId != null) {
      final maxTab = tabs.firstWhere(
        (t) => t.id == maximizedWindowId,
        orElse: () => activeTab,
      );
      final bar = BrowserWindowMaximizedBar(
        onBackToStack: onBackToStack,
        onOpenOptions: (anchor) => onOpenOptions(maxTab, anchor),
        onExit: onExit,
      );
      return NanoViewportColumn(
        header: Column(
          children: [
            if (drawerInHeader) NanoDrawerHeader(child: bar) else bar,
            _find(reg, maxTab),
          ],
        ),
        body: pages.pane(context, maxTab),
      );
    }

    final allMin = minimizedWindowIds.length >= tabs.length;
    final activeIdx = tabs
        .indexWhere((t) => t.id == tabState.activeTabId)
        .clamp(0, tabs.isNotEmpty ? tabs.length - 1 : 0);
    final bar = BrowserWindowStackBar(
      tabCount: tabs.length,
      allMinimized: allMin,
      onToggleAllMinimized: onToggleAllMinimized,
      onAddTab: onAddTab,
      onOpenCarousel: onOpenCarousel,
      onOpenFocused: onOpenFocused,
      onOpenSplit: onOpenSplit,
      onOpenOptions: (anchor) => onOpenOptions(activeTab, anchor),
      onExit: onExit,
    );
    final stackBar = drawerInHeader ? NanoDrawerHeader(child: bar) : bar;
    final header = Column(children: [stackBar, _find(reg, activeTab)]);

    // En apaisado (landscape), dividimos la vista desde 640 dp (teléfonos apaisados y tablets)
    // si hay al menos dos pestañas distintas disponibles.
    if (isLand && tabs.isNotEmpty) {
      final next = tabs[(activeIdx + 1) % tabs.length];
      final split = width >= 640.0 && next.id != activeTab.id;
      return NanoViewportColumn(
        header: header,
        body: split
            ? BrowserResizableSplit(
                left: pages.pane(context, activeTab, isActive: true),
                right: pages.pane(context, next, isActive: false),
              )
            : pages.pane(context, activeTab),
      );
    }

    return NanoViewportColumn(
      header: header,
      body: BrowserWindowsThumbnailGrid(
        tabs: tabs,
        activeTabId: tabState.activeTabId,
        registry: reg,
        scrollController: scrollController,
        onSelectTab: (id) {
          ref.read(browserTabProvider.notifier).selectTab(id);
          onOpenFocused();
        },
        onCloseTab: onCloseTab,
      ),
    );
  }
}
