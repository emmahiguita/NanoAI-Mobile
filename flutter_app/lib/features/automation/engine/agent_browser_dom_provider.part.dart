// agent_browser_dom_provider.part.dart — Inyección de automatización DOM, Red y PC7.
// QUÉ HACE: Conecta `BrowserDomToolHandler` y `WebToolHandler` con `BrowserTabNotifier`,
//   `BrowserWebViewRegistry`, `BrowserDevToolsTelemetry`, `BrowserServiceInspector` y `BrowserPc7Service`.
// CÓMO FUNCIONA: Resuelve pestañas por ID, índice o título, evita abrir pestañas duplicadas en
//   `browser.navigate` y expone telemetría HTTP/Cookies/Consola en vivo a los agentes.
// POR QUÉ EXISTE: Separa el cableado del navegador del dispatcher general (< 199 líneas, SRP).

part of 'agent_dependencies.dart';

/// Ejecuta navegación inteligente: reutiliza la pestaña activa salvo que se pida `newTab`.
/// Recibe [BrowserTabNotifier] inyectado en construcción para evitar `ref.read` sobre un
/// provider con dependencias marcadas como sucias (`!_didChangeDependency`).
void _openOrNavigateBrowserTab(
  BrowserTabNotifier notifier,
  String url, {
  bool newTab = false,
}) {
  final active = notifier.currentState.activeTab;
  if (newTab || active.hasIsolatedProfile) {
    notifier.addTab(initialUrl: url);
    return;
  }
  notifier.updateActiveTab(
    url: url,
    isLoading: true,
    progress: 0.1,
    clearError: true,
  );
}

/// Proveedor completo de automatización DOM, control de pestañas, DevTools y PC7.
final browserDomToolHandlerProvider = Provider<BrowserDomToolHandler>((ref) {
  final tabNotifier = ref.read(browserTabProvider.notifier);
  final webViewRegistry = ref.read(browserWebViewRegistryProvider);
  final telemetry = ref.read(browserDevToolsTelemetryProvider);
  final pc7Service = ref.read(browserPc7ServiceProvider);

  InAppWebViewController? readActiveController() {
    final activeTab = tabNotifier.currentState.activeTab;
    return webViewRegistry.controllerFor(activeTab.id);
  }

  Future<void> openBrowserUrl(String url) async {
    _openOrNavigateBrowserTab(tabNotifier, url, newTab: true);
    try {
      final currentPath = AppRouter.router.routeInformationProvider.value.uri.path;
      if (currentPath != '/browser') AppRouter.router.push('/browser');
    } catch (_) {}
  }

  NanoYouTubeVoiceBridge.instance.attach(
    controllerReader: readActiveController,
    openTab: openBrowserUrl,
  );

  final fallbackHttp = WebToolHandler();

  return BrowserDomToolHandler(
    activeControllerSource: readActiveController,
    activeUrlSource: () => tabNotifier.currentState.activeTab.url,
    tabsSource: () {
      final state = tabNotifier.currentState;
      return [
        for (var i = 0; i < state.tabs.length; i++)
          {
            'index': i + 1,
            'id': state.tabs[i].id,
            'title': state.tabs[i].title,
            'url': state.tabs[i].url,
            'active': state.tabs[i].id == state.activeTabId,
            'profileId': state.tabs[i].profileId,
            'isolated': state.tabs[i].hasIsolatedProfile,
          },
      ];
    },
    openUrlFallback: (url) async {
      await openBrowserUrl(url);
      return 'Abriendo en Nano Browser: $url';
    },
    fetchUrlFallback: fallbackHttp.fetchWeb,
    selectTabCallback: (target) {
      final state = tabNotifier.currentState;
      final q = target.trim().toLowerCase();
      if (q.isEmpty) return false;
      final asIndex = int.tryParse(q);
      final match = (asIndex != null && asIndex >= 1 && asIndex <= state.tabs.length)
          ? state.tabs[asIndex - 1]
          : state.tabs.where((t) =>
              t.id.toLowerCase() == q ||
              t.title.toLowerCase().contains(q) ||
              t.url.toLowerCase().contains(q)).firstOrNull;
      if (match == null) return false;
      tabNotifier.selectTab(match.id);
      unawaited(webViewRegistry.resumeTab(match.id));
      return true;
    },
    closeTabCallback: (target) {
      final state = tabNotifier.currentState;
      final id = (target == null || target.isEmpty)
          ? state.activeTabId
          : state.tabs
              .where((t) =>
                  t.id == target ||
                  t.title.toLowerCase().contains(target.toLowerCase()))
              .firstOrNull
              ?.id;
      if (id == null) return false;
      telemetry.removeTab(id);
      tabNotifier.closeTab(id);
      return true;
    },
    inspectServicesCallback: () async {
      final active = tabNotifier.currentState.activeTab;
      final ctrl = readActiveController();
      if (ctrl == null) return '[browser.inspect_services] No hay pestaña activa inicializada.';
      final snap = await BrowserServiceInspector.capture(
        ctrl,
        pageUrl: active.url,
        liveResources: telemetry.resourcesFor(active.id),
        liveConsole: telemetry.consoleFor(active.id),
      );
      if (snap == null) return '[browser.inspect_services] No se pudo capturar telemetría.';
      final reqs = snap.resources.take(30).map((r) =>
          '${r.statusBadge} ${r.method.isEmpty ? r.initiator : r.method} '
          '${r.host}${r.path} (${r.durationMs}ms, ${r.transferBytes}B'
          '${r.blockedReason.isNotEmpty ? ", ${r.blockedReason}" : ""})').join('\n');
      return 'Host: ${snap.pageHost} | DOM: ${snap.domElementsCount} nodos\n'
          'Stack detectado: ${snap.detectedLibraries.isEmpty ? "ninguno" : snap.detectedLibraries.join(", ")}\n'
          'Cookies Nativas (incl. HttpOnly): ${snap.nativeCookies.length}\n'
          'Red en vivo (${snap.resources.length}):\n$reqs\n'
          'Consola (${snap.consoleLogs.length}):\n${snap.consoleLogs.take(20).join("\n")}\n'
          'Workers (${snap.serviceWorkers.length}):\n${snap.serviceWorkers.join("\n")}';
    },
    queryPc7Callback: (lib, query) async {
      final targetLib = lib.isNotEmpty ? lib : 'flutter_inappwebview';
      final res = await pc7Service.searchAndQueryDocs(
            libraryOrId: targetLib,
            query: query,
          );
      return res.content;
    },
  );
});
