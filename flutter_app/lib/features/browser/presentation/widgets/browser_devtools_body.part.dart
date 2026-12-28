// browser_devtools_body.part.dart — Enrutador de secciones del Workspace DevTools.
// QUÉ HACE: Conecta cada pestaña seleccionada (`network`, `elements`, `console`, `storage`, `pc7`)
//   con su componente especializado y el flujo reactivo de [BrowserDevToolsTelemetry].
// CÓMO FUNCIONA: Extiende [_BrowserServiceInspectorSheetState] sin duplicar estado ni controladores.
// POR QUÉ EXISTE: Garantiza separación de responsabilidades y archivos < 199 líneas (SRP).

part of 'browser_service_inspector_sheet.dart';

extension _BrowserDevToolsSectionBody on _BrowserServiceInspectorSheetState {
  /// Sincroniza el `UserScript` DevTools si el controlador cambia o aparece tras `onWebViewCreated`.
  void _syncAttachedController() {
    final ctrl = _effectiveController;
    if (identical(_attachedCtrl, ctrl)) return;
    _detachProbe(_attachedCtrl);
    _attachedCtrl = ctrl;
    _attachProbe(ctrl);
  }

  /// Refresca automáticamente DOM, Cookies, Storage y PC7 al concluir cada navegación real.
  void _onTelemetryChanged() {
    if (!mounted) return;
    _syncAttachedController();
    final rev = _telemetry.pageLoadRevision;
    if (rev != _lastLoadRev && _telemetry.lastCompletedTabId == _effectiveTabId) {
      _lastLoadRev = rev;
      _refreshSnapshot();
    }
  }

  /// Registra la sonda JS en `AT_DOCUMENT_START` y la ejecuta en vivo sobre el DOM actual.
  /// Protege el vídeo activo ante el redimensionado del WebView al abrir DevTools.
  void _attachProbe(InAppWebViewController? ctrl) {
    if (ctrl == null) return;
    ctrl.evaluateJavascript(source: 'window.__nanoMediaBridge?.markBackground?.(3500);');
    ctrl.addUserScript(
      userScript: UserScript(
        groupName: BrowserServiceInspector.scriptGroup,
        source: BrowserServiceInspector.interceptorScript,
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
      ),
    );
    ctrl.evaluateJavascript(source: BrowserServiceInspector.interceptorScript);
  }

  /// Retira el `UserScript`, silencia `PerformanceObserver`/IPC y apaga el overlay selector.
  void _detachProbe(InAppWebViewController? ctrl) {
    if (ctrl == null) return;
    BrowserServiceInspector.setPickerMode(ctrl, false);
    BrowserServiceInspector.setProbeActive(ctrl, false);
    ctrl.removeUserScriptsByGroupName(groupName: BrowserServiceInspector.scriptGroup);
  }

  /// Evalúa JS / `await` en vivo garantizando salida en consola incluso sin bridge previo.
  Future<void> _evalConsoleJs() async {
    final ctrl = _effectiveController, code = _jsCtrl.text.trim();
    if (ctrl == null || code.isEmpty) return;
    _jsCtrl.clear();
    final res = await BrowserServiceInspector.evalJs(ctrl, code);
    if (!res.bridged && mounted) {
      ref.read(browserDevToolsTelemetryProvider).onNativeConsoleMessage(
        tabId: _effectiveTabId,
        level: res.output.startsWith('Error') ? 'ERROR' : 'EVAL',
        message: '> $code => ${res.output}',
      );
    }
  }

  /// Activa o desactiva el selector visual táctil de elementos sobre el WebView vivo.
  Future<void> _toggleElementPicker() async {
    final ctrl = _effectiveController;
    if (ctrl == null) return;
    final tabId = _effectiveTabId;
    final telemetry = ref.read(browserDevToolsTelemetryProvider);
    final next = !telemetry.isPickerActive(tabId);
    await BrowserServiceInspector.setPickerMode(ctrl, next);
    if (!mounted) return;
    telemetry.setPickerState(tabId, next);
    if (next && !widget.isDocked) {
      Navigator.of(context).pop();
      telemetry.openDocked('elements');
    }
  }

  /// Elimina una cookie real del origen actual respetando el aislamiento `MULTI_PROFILE`.
  Future<void> _deleteNativeCookie(BrowserCookieEntry cookie) async {
    if (!widget.pageUrl.startsWith('http')) return;
    final tab = ref.read(browserTabProvider).tabs
        .where((t) => t.id == _effectiveTabId)
        .firstOrNull;
    if (tab?.hasIsolatedProfile == true) {
      final ctrl = _effectiveController;
      if (ctrl == null) return;
      final path = cookie.path.isEmpty ? '/' : cookie.path;
      await ctrl.evaluateJavascript(
        source:
            'document.cookie = ${jsonEncode('${cookie.name}=; expires=Thu, 01 Jan 1970 00:00:00 GMT; path=$path')};',
      );
      if (!mounted) return;
      BrowserDialogHelper.showFeedback(context, 'Cookie ${cookie.name} eliminada (perfil aislado)');
      await _refreshSnapshot();
      return;
    }
    await CookieManager.instance().deleteCookie(
      url: WebUri(widget.pageUrl),
      name: cookie.name,
      domain: cookie.domain.isEmpty ? null : cookie.domain,
      path: cookie.path,
    );
    if (!mounted) return;
    BrowserDialogHelper.showFeedback(context, 'Cookie ${cookie.name} eliminada');
    await _refreshSnapshot();
  }

  /// Enruta el cuerpo central según la pestaña activa del workspace DevTools.
  Widget _buildActiveBody(
    InAppWebViewController ctrl,
    BrowserDevToolsTelemetry telemetry,
    String id,
    List<BrowserInspectedResource> liveNet,
    List<BrowserConsoleEntry> liveLogs,
    bool pickerOn,
    String section,
  ) => switch (section) {
    'elements' => BrowserDevToolsElementsView(
      controller: ctrl,
      snapshot: _snapshot,
      selectedElement: telemetry.selectedElementFor(id),
      isPickerActive: pickerOn,
      onTogglePicker: _toggleElementPicker,
      onElementSelected: (el) => telemetry.setSelectedElement(id, el),
    ),
    'console' => _buildConsoleTab(liveLogs),
    'storage' => BrowserDevToolsStorageView(
      snapshot: _snapshot,
      onDeleteCookie: _deleteNativeCookie,
    ),
    'pc7' => BrowserDevToolsPc7View(
      detectedLibraries: _snapshot?.detectedLibraries ?? const [],
    ),
    'automation' => BrowserDevToolsAutomationView(
      controller: ctrl,
      pageUrl: widget.pageUrl,
    ),
    'security' => BrowserDevToolsSecurityView(
      controller: ctrl,
      pageUrl: widget.pageUrl,
      resources: liveNet,
      nativeCookies: _snapshot?.nativeCookies ?? const [],
      onOpenUrlTab: (url) =>
          ref.read(browserTabProvider.notifier).addTab(initialUrl: url),
    ),
    _ => BrowserDevToolsNetworkView(
      resources: liveNet,
      preserveLog: telemetry.preserveLog,
      onTogglePreserveLog: telemetry.setPreserveLog,
      onClear: () => telemetry.clearNetwork(id),
      rowBuilder: (item, sel, trk, maxT, onTap) => _NetworkWaterfallRow(
        resource: item,
        isSelected: sel,
        isTracker: trk,
        timelineMaxMs: maxT,
        onTap: onTap,
      ),
    ),
  };

  /// Abre WebView2/Chromium DevTools nativo en escritorio (Windows/macOS/Linux).
  Future<void> _openNativeDesktopDevTools() async {
    final ctrl = _effectiveController;
    if (ctrl == null || !mounted) return;
    try {
      await ctrl.openDevTools();
    } catch (e) {
      if (mounted) BrowserDialogHelper.showFeedback(context, 'DevTools nativo: $e');
    }
  }
}
