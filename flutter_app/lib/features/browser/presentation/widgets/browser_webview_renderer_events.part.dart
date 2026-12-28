// browser_webview_renderer_events.part.dart — Eventos de motor, consola y fallos de red.
//
// QUÉ HACE:
// Traduce la caída del proceso render a estado recuperable y canaliza mensajes nativos
// de consola (`ConsoleMessage`: CORS, CSP, errores de sintaxis) y fallos HTTP hacia DevTools.
//
// CÓMO FUNCIONA:
// Extiende [BrowserWebViewLifecycleHandler] reportando telemetría verificada a [BrowserDevToolsTelemetry].
//
// POR QUÉ EXISTE:
// Mantiene `browser_webview_lifecycle_handler.dart` por debajo de 199 líneas (SRP).

part of 'browser_webview_lifecycle_handler.dart';

extension BrowserWebViewRendererEvents on BrowserWebViewLifecycleHandler {
  /// Canaliza errores/avisos nativos del motor Chromium/WebKit hacia la Consola DevTools.
  void onConsoleMessage(InAppWebViewController ctrl, ConsoleMessage msg) {
    if (!owns(ctrl)) return;
    ref.read(browserDevToolsTelemetryProvider).onNativeConsoleMessage(
      tabId: tab.id,
      level: msg.messageLevel.toString().split('.').last,
      message: msg.message,
    );
  }

  /// Registra errores de transporte o HTTP en el analizador de red para todo recurso.
  void reportDevToolsNetworkFailure(
    WebResourceRequest request, {
    required int statusCode,
    required String reason,
  }) {
    ref.read(browserDevToolsTelemetryProvider).onNativeNetworkFailure(
      tabId: tab.id,
      url: request.url.toString(),
      method: request.method ?? 'GET',
      statusCode: statusCode,
      reason: reason,
    );
  }

  /// Registra fallos de red/SSL en DevTools y muestra error solo en main frame.
  void onReceivedError(
    InAppWebViewController ctrl,
    WebResourceRequest request,
    WebResourceError error,
  ) {
    if (!owns(ctrl) ||
        error.type == WebResourceErrorType.CANCELLED ||
        error.description.contains('ERR_ABORTED') ||
        error.description.startsWith('domain=WebKitErrorDomain, code=102,')) {
      return;
    }
    reportDevToolsNetworkFailure(request, statusCode: 599, reason: error.description);
    if (request.isForMainFrame != true) return;
    final failed = request.url.uriValue;
    reportedUrl = failed.scheme == 'http' || failed.scheme == 'https'
        ? failed.toString()
        : reportedUrl;
    ref.read(browserTabProvider.notifier).updateTabById(
      tab.id,
      url: reportedUrl,
      hasError: true,
      errorCode: error.type.toNativeValue(),
      errorMessage: error.description,
      isLoading: false,
      progress: 0.0,
    );
  }

  /// Registra códigos HTTP >= 400 en DevTools sin tapar el HTML real del sitio.
  /// (Los fallos reales de transporte/DNS/SSL ya muestran error desde `onReceivedError`).
  void onReceivedHttpError(
    InAppWebViewController ctrl,
    WebResourceRequest request,
    WebResourceResponse res,
  ) {
    final code = res.statusCode ?? 0;
    if (!owns(ctrl) || code < 400) return;
    reportDevToolsNetworkFailure(
      request,
      statusCode: code,
      reason: res.reasonPhrase ?? 'HTTP $code',
    );
    if (request.isForMainFrame != true) return;
    ref.read(browserTabProvider.notifier).updateTabById(
      tab.id,
      isLoading: false,
    );
  }

  static final Map<String, DateTime> _lastCrashAtByTab = <String, DateTime>{};

  /// Recupera el estado ante la muerte del proceso render de Chromium (OOM o fallo nativo).
  /// Auto-recupera sin pantalla de error si Android reclamó RAM o si no hay bucle (< 30s).
  void onRenderProcessGone(
    InAppWebViewController ctrl,
    RenderProcessGoneDetail detail,
  ) {
    if (!owns(ctrl)) return;
    final now = DateTime.now();
    final prev = _lastCrashAtByTab[tab.id];
    final inCrashLoop = detail.didCrash &&
        prev != null &&
        now.difference(prev) < const Duration(seconds: 30);
    if (detail.didCrash) {
      if (_lastCrashAtByTab.length >= 24) _lastCrashAtByTab.clear();
      _lastCrashAtByTab[tab.id] = now;
    }
    if (inCrashLoop) {
      _invalidateRenderer('El proceso de la página se cerró repetidamente.');
      onRenderProcessLost();
      return;
    }
    ++_loadGeneration;
    cancelThumbnail();
    audioHandler.clearSource(tab.id);
    onRenderProcessLost();
  }

  /// WebKit puede recargar sobre la misma vista y conservar el historial nativo.
  void onWebContentProcessDidTerminate(InAppWebViewController ctrl) {
    if (owns(ctrl)) {
      _invalidateRenderer('WebKit cerró la página. Pulsa Reintentar.');
    }
  }

  /// Actualiza historial (canGoBack/canGoForward) en paralelo y miniatura en SPAs.
  Future<void> onUpdateVisitedHistory(
    InAppWebViewController ctrl,
    WebUri? url,
    bool? isReload,
  ) async {
    if (!owns(ctrl) || url == null) return;
    final generation = _loadGeneration;
    final urlStr = reportedUrl = url.toString();
    try {
      // Consultamos estado de navegación y título en paralelo para registrar SPAs (YouTube).
      final results = await Future.wait<Object?>([
        ctrl.canGoBack(),
        ctrl.canGoForward(),
        ctrl.getTitle(),
      ]);
      final canBack = results[0] == true;
      final canFwd = results[1] == true;
      final title = (results[2] as String?)?.trim() ?? '';
      if (!owns(ctrl) || generation != _loadGeneration || reportedUrl != urlStr) {
        return;
      }
      ref.read(browserTabProvider.notifier).updateTabById(
        tab.id,
        url: urlStr,
        title: title.isNotEmpty ? title : null,
        canGoBack: canBack,
        canGoForward: canFwd,
      );
      if (!tab.hasIsolatedProfile && urlStr.startsWith('http')) {
        ref.read(browserHistoryProvider.notifier).recordVisit(urlStr, title);
      }
      _injectDomainCosmetics(ctrl, urlStr);
      final useDesktop = identity.usesDesktop(urlStr);
      unawaited(
        ctrl.evaluateJavascript(
          source: useDesktop && !identity.usesAdaptiveDesktop(urlStr)
              ? BrowserScripts.desktopViewportAdapterScript
              : BrowserScripts.platformMobileViewportAdapterScript,
        ),
      );
      if (ref.read(browserWebViewRegistryProvider).screenshotFor(tab.id) == null) {
        _scheduleThumbnail(ctrl);
      }
    } catch (_) {}
  }

  /// Cancela trabajo de la página terminada y hace visible el reintento.
  void _invalidateRenderer(String message) {
    ++_loadGeneration;
    cancelThumbnail();
    audioHandler.clearSource(tab.id);
    ref.read(browserTabProvider.notifier).updateTabById(
      tab.id,
      hasError: true,
      errorMessage: message,
      isLoading: false,
      progress: 0,
    );
  }
}
