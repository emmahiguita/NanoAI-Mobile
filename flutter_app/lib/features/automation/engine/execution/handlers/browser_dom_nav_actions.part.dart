// browser_dom_nav_actions.part.dart — Lectura SPA, Scroll, Control de Pestañas, Red y PC7.
// QUÉ HACE: Extiende [BrowserDomToolHandler] con lectura real del DOM renderizado (`readPage`),
//   desplazamiento (`scrollPage`), control de navegación/pestañas (`navigateControl`),
//   inspección DevTools en vivo (`inspectServices`) y consulta al Plugin PC7 (`queryPc7`).
// CÓMO FUNCIONA: Opera directamente sobre el `InAppWebViewController` activo validando orígenes
//   con [BrowserSecurityFirewall] antes de devolver contenido al agente.
// POR QUÉ EXISTE: Hace que todo Nano Browser sea 100% automatizable en < 199 líneas (SRP).

part of 'browser_dom_tool_handler.dart';

extension BrowserDomNavActions on BrowserDomToolHandler {
  /// Extrae el texto ya renderizado del DOM vivo (SPAs) o usa fallback HTTP si se pide otra URL.
  Future<String> readPage(ToolCall call) async {
    final requestedUrl =
        (call.textArg ?? call.selectorArg ?? (call.args?['url'] as String?) ?? '')
            .trim();
    final activeUrl = _activeUrlSource?.call() ?? '';
    if (requestedUrl.isNotEmpty &&
        requestedUrl != activeUrl &&
        _fetchUrlFallback != null) {
      return _fetchUrlFallback(requestedUrl);
    }
    final ctrl = await _waitForController();
    if (ctrl == null) {
      if (requestedUrl.isNotEmpty && _fetchUrlFallback != null) {
        return _fetchUrlFallback(requestedUrl);
      }
      return '[browser.read_page] No hay pestaña activa inicializada en Nano Browser.';
    }
    final current = (await ctrl.getUrl())?.toString() ?? activeUrl;
    if (current.isNotEmpty && !BrowserSecurityFirewall.isAllowedUrl(current)) {
      return '[browser.read_page:blocked] Origen bloqueado por BrowserSecurityFirewall: $current';
    }
    try {
      final raw = await ctrl.evaluateJavascript(
        source: BrowserDomScripts.extractReadablePageScript,
      );
      final map = raw is String ? jsonDecode(raw) : raw;
      if (map is! Map) return '[browser.read_page] Sin contenido legible.';
      final links = ((map['links'] as List?) ?? const [])
          .map((l) => l is Map ? '- ${l['text']}: ${l['href']}' : '')
          .where((s) => s.isNotEmpty)
          .join('\n');
      return 'Página activa: ${map['title'] ?? ''}\nURL: ${map['url'] ?? current}\n\n'
          '${map['text'] ?? ''}'
          '${links.isEmpty ? '' : '\n\nEnlaces principales:\n$links'}';
    } catch (e) {
      return '[browser.read_page:error] $e';
    }
  }

  /// Desplaza el viewport del WebView activo (`down`, `up`, `top`, `bottom` o hacia `selector`).
  Future<String> scrollPage(ToolCall call) async {
    final ctrl = await _waitForController();
    if (ctrl == null) return '[browser.scroll] No hay pestaña WebView activa.';
    final direction =
        ((call.args?['direction'] as String?) ?? call.textArg ?? 'down').trim();
    final selector =
        (call.selectorArg ?? (call.args?['selector'] as String?))?.trim();
    final pixels = ((call.args?['pixels'] as num?)?.toInt() ?? 520).clamp(100, 2400);
    try {
      final raw = await ctrl.evaluateJavascript(
        source: BrowserDomScripts.buildScrollScript(
          direction: direction,
          selector: (selector != null && selector.isNotEmpty) ? selector : null,
          pixels: pixels,
        ),
      );
      final map = raw is String ? jsonDecode(raw) : raw;
      if (map is! Map || map['ok'] != true) {
        return '[browser.scroll:failed] ${map is Map ? map['reason'] : 'Error al desplazar'}';
      }
      return '[browser.scroll] Posición Y=${map['scrollY']}/${map['maxScrollY']}'
          '${map['atBottom'] == true ? ' (fin de página)' : ''}.';
    } catch (e) {
      return '[browser.scroll:error] $e';
    }
  }

  /// Ejecuta navegación nativa (`back`, `forward`, `reload`, `select_tab`, `close_tab`).
  Future<String> navigateControl(ToolCall call) async {
    final rawTool = call.tool.trim().toLowerCase();
    final action = switch (rawTool) {
      'browser.back' => 'back',
      'browser.forward' => 'forward',
      'browser.reload' => 'reload',
      'browser.select_tab' => 'select_tab',
      'browser.close_tab' => 'close_tab',
      _ => ((call.args?['action'] as String?) ?? call.textArg ?? 'reload')
          .trim()
          .toLowerCase(),
    };
    final target = (call.selectorArg ??
            (call.args?['target'] as String?) ??
            (call.args?['tabId'] as String?) ??
            call.textArg ??
            '')
        .trim();

    if (action == 'select_tab') {
      final ok = _selectTabCallback?.call(target) ?? false;
      return ok
          ? '[browser.select_tab] Pestaña "$target" activada.'
          : '[browser.select_tab:failed] No se encontró la pestaña "$target".';
    }
    if (action == 'close_tab') {
      final ok = _closeTabCallback?.call(target.isEmpty ? null : target) ?? false;
      return ok
          ? '[browser.close_tab] Pestaña cerrada correctamente.'
          : '[browser.close_tab:failed] No se pudo cerrar la pestaña.';
    }

    final ctrl = await _waitForController();
    if (ctrl == null) return '[browser.nav] No hay pestaña WebView activa.';
    switch (action) {
      case 'back':
        if (!await ctrl.canGoBack()) return '[browser.back] No hay historial previo.';
        await ctrl.goBack();
        return '[browser.back] Navegación atrás ejecutada.';
      case 'forward':
        if (!await ctrl.canGoForward()) {
          return '[browser.forward] No hay historial siguiente.';
        }
        await ctrl.goForward();
        return '[browser.forward] Navegación adelante ejecutada.';
      default:
        await ctrl.reload();
        return '[browser.reload] Página recargada.';
    }
  }

  /// Devuelve el informe en tiempo real del Analizador de Red, Consola, Cookies y Stack.
  Future<String> inspectServices() async {
    if (_inspectServicesCallback != null) return _inspectServicesCallback();
    return '[browser.inspect_services] Inspector no vinculado.';
  }

  /// Consulta documentación técnica oficial en vivo mediante el Plugin PC7 (Context7 MCP).
  Future<String> queryPc7(ToolCall call) async {
    if (_queryPc7Callback == null) {
      return '[pc7.query_docs] Servicio PC7 no disponible.';
    }
    final lib = ((call.args?['library'] as String?) ??
            (call.args?['libraryId'] as String?) ??
            call.selectorArg ??
            '')
        .trim();
    final query =
        ((call.args?['query'] as String?) ?? call.textArg ?? '').trim();
    return _queryPc7Callback(lib, query);
  }

  /// Ejecuta auditoría real HTTP/TLS/CORS/TCP/Cookies/DOM sobre la pestaña o URL dada.
  Future<String> auditSecurity(ToolCall call) async {
    final requested =
        (call.textArg ?? call.selectorArg ?? (call.args?['url'] as String?) ?? '')
            .trim();
    final ctrl = await _waitForController();
    final current = requested.isNotEmpty
        ? requested
        : ((await ctrl?.getUrl())?.toString() ?? _activeUrlSource?.call() ?? '');
    if (current.isEmpty) {
      return '[browser.audit_security] Abre una URL http/https o pasa {"url":"..."}.';
    }
    final report = await BrowserSecurityAuditor.audit(
      pageUrl: current,
      controller: requested.isEmpty ? ctrl : null,
    );
    return report.toSummaryReport();
  }
}
