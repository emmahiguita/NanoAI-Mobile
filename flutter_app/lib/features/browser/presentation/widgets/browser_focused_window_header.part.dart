// QUÉ HACE: Construye la cabecera adaptable del navegador enfocado (barra URL, tira de pestañas y buscar en página).
// CÓMO FUNCIONA: En modo horizontal ancho (compactLandscape) fusiona barra URL y pestañas en una sola Row; en vertical o carrusel las apila.
// POR QUÉ EXISTE: Separa la lógica responsiva de cabecera (SRP) manteniendo BrowserFocusedWindow por debajo de 200 líneas.

part of 'browser_focused_window.dart';

extension _BrowserFocusedWindowHeader on BrowserFocusedWindow {
  /// Construye la cabecera del navegador adaptándose al espacio horizontal disponible.
  Widget _buildBrowserWindowHeader({
    required BuildContext context,
    required Widget topBar,
    required BrowserWebViewRegistry registry,
    required BrowserTabModel active,
    required bool carousel,
  }) {
    final screenSize = MediaQuery.sizeOf(context);
    final compactLandscape =
        !carousel &&
        screenSize.width >= 760 &&
        screenSize.width > screenSize.height &&
        screenSize.height < 540;
    final headerBar = isEmbedded ? topBar : NanoDrawerHeader(child: topBar);
    final tabsStrip = BrowserWindowTabsStrip(
      tabs: tabState.tabs,
      activeTabId: tabState.activeTabId,
      onCloseTab: onCloseTab,
      onAddTab: onAddTab,
      onSelectTab: onSelectFocusedTab,
    );

    return Column(
      children: [
        // En modo horizontal ancho fusiona barra URL y pestañas en una sola fila
        // para maximizar el área útil de lectura web sin solapar controles.
        if (compactLandscape)
          Row(
            children: [
              Expanded(flex: 5, child: headerBar),
              Expanded(flex: 4, child: tabsStrip),
            ],
          )
        else ...[
          headerBar,
          if (!carousel) tabsStrip,
        ],
        if (showFindInPage)
          BrowserFindInPageWidget(
            controller: registry.controllerFor(active.id),
            onClose: onCloseFindInPage,
          ),
      ],
    );
  }
}
