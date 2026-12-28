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
    final theme = Theme.of(context);
    final headerBg = theme.brightness == Brightness.dark
        ? theme.colorScheme.surface.withValues(alpha: 0.96)
        : theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.96);
    final headerBar = isEmbedded
        ? topBar
        : ColoredBox(color: headerBg, child: NanoDrawerHeader(child: topBar));
    final tabsStrip = BrowserWindowTabsStrip(
      tabs: tabState.tabs,
      activeTabId: tabState.activeTabId,
      onCloseTab: onCloseTab,
      onAddTab: onAddTab,
      onSelectTab: onSelectFocusedTab,
      onReorderTabs: onReorderTabs,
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
          // Muestra la tira de pestañas solo con 2+ pestañas abiertas (+40 dp útiles con 1 pestaña).
          if (!carousel && tabState.tabs.length > 1) tabsStrip,
        ],
        if (showFindInPage)
          BrowserFindInPageWidget(
            controller: registry.controllerFor(active.id),
            onClose: onCloseFindInPage,
          ),
      ],
    );
  }

  /// Atajos reales de inspección en PC: `F12` DevTools acoplado, `Ctrl+Shift+I` nativo WebView2, `Ctrl+Shift+C` selector DOM.
  Widget _wrapDesktopInspectorShortcuts({
    required BuildContext context,
    required WidgetRef ref,
    required BrowserWebViewRegistry registry,
    required BrowserTabModel active,
    required Widget child,
  }) {
    if (!Platform.isWindows && !Platform.isLinux && !Platform.isMacOS) {
      return child;
    }
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.f12): () =>
            ref.read(browserDevToolsTelemetryProvider).toggleDocked(),
        const SingleActivator(LogicalKeyboardKey.keyI, control: true, shift: true): () {
          final ctrl = registry.controllerFor(active.id);
          if (ctrl != null && Platform.isWindows) {
            unawaited(ctrl.openDevTools());
          } else {
            ref.read(browserDevToolsTelemetryProvider).openDocked('elements');
          }
        },
        const SingleActivator(LogicalKeyboardKey.keyC, control: true, shift: true): () async {
          final telemetry = ref.read(browserDevToolsTelemetryProvider);
          telemetry.openDocked('elements');
          final ctrl = registry.controllerFor(active.id);
          if (ctrl == null) return;
          await ctrl.evaluateJavascript(source: BrowserServiceInspector.interceptorScript);
          await BrowserServiceInspector.setPickerMode(ctrl, true);
          telemetry.setPickerState(active.id, true);
        },
      },
      child: child,
    );
  }

  Widget _frameViewport(BuildContext context, double radius, Widget child) =>
      Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(radius),
          border: isEmbedded
              ? Border.all(color: Theme.of(context).colorScheme.outlineVariant)
              : null,
        ),
        child: isEmbedded
            ? ClipRRect(borderRadius: BorderRadius.circular(radius), child: child)
            : child,
      );
}
