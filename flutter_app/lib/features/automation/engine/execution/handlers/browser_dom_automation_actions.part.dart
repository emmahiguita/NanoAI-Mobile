// browser_dom_automation_actions.part.dart — Acciones avanzadas y orquestador multi-paso `runFlow` (< 190 líneas).
//
// QUÉ HACE:
// Amplía [BrowserDomToolHandler] con `hoverElement`, `pressKey`, `extractStructured`,
// `evalJs` y `runFlow` (secuencias de automatización multi-paso deterministas en el DOM vivo).
//
// CÓMO FUNCIONA:
// Reutiliza `_waitForController()`, valida orígenes con `BrowserSecurityFirewall.isAllowedUrl`,
// acota `runFlow` a máximo 20 pasos y aborta de inmediato si un paso falla o es bloqueado.
//
// POR QUÉ EXISTE:
// Completa la automatización web al 100% en Nano Browser manteniendo SRP (< 199 líneas).

part of 'browser_dom_tool_handler.dart';

extension BrowserDomAutomationActions on BrowserDomToolHandler {
  /// Dispara hover real sobre un selector o texto para desplegar menús y tooltips web.
  Future<String> hoverElement(ToolCall call) async {
    final ctrl = await _waitForController();
    if (ctrl == null) return '[browser.hover] No hay pestaña WebView activa.';
    final activeUrl = _activeUrlSource?.call() ?? '';
    if (activeUrl.isNotEmpty && !BrowserSecurityFirewall.isAllowedUrl(activeUrl)) {
      return '[browser.hover:blocked] Origen bloqueado por BrowserSecurityFirewall.';
    }
    final sel = (call.selectorArg ?? call.textArg ?? (call.args?['selector'] as String?) ?? '').trim();
    if (sel.isEmpty) return '[browser.hover] Se requiere "selector".';
    try {
      final raw = await ctrl.evaluateJavascript(
        source: BrowserDomAutomationScripts.buildHoverScript(selector: sel),
      );
      final map = raw != null ? jsonDecode(raw.toString()) as Map<String, dynamic> : null;
      if (map == null || map['ok'] != true) {
        return '[browser.hover:failed] ${map?['reason'] ?? 'No se pudo hacer hover'}';
      }
      return '[browser.hover] Hover ejecutado sobre "${map['tag']}" (${map['text'] ?? sel}).';
    } catch (e) {
      return '[browser.hover:error] $e';
    }
  }

  /// Envía una tecla real (`Enter`, `Tab`, `Escape`, `ArrowDown`) al elemento indicado o al foco.
  Future<String> pressKey(ToolCall call) async {
    final ctrl = await _waitForController();
    if (ctrl == null) return '[browser.press_key] No hay pestaña WebView activa.';
    final key = ((call.args?['key'] as String?) ?? call.textArg ?? 'Enter').trim();
    final sel = (call.selectorArg ?? (call.args?['selector'] as String?))?.trim();
    try {
      final raw = await ctrl.evaluateJavascript(
        source: BrowserDomAutomationScripts.buildPressKeyScript(
          key: key,
          selector: (sel != null && sel.isNotEmpty) ? sel : null,
          ctrl: call.args?['ctrl'] == true,
          shift: call.args?['shift'] == true,
          alt: call.args?['alt'] == true,
        ),
      );
      final map = raw != null ? jsonDecode(raw.toString()) as Map<String, dynamic> : null;
      if (map == null || map['ok'] != true) {
        return '[browser.press_key:failed] ${map?['reason'] ?? 'Error enviando tecla'}';
      }
      return '[browser.press_key] Tecla "$key" enviada a <${map['target']}>.';
    } catch (e) {
      return '[browser.press_key:error] $e';
    }
  }

  /// Extrae estructura JSON real de tablas, formularios, enlaces, meta y medios del DOM activo.
  Future<String> extractStructured(ToolCall call) async {
    final ctrl = await _waitForController();
    if (ctrl == null) return '[browser.extract_structured] No hay pestaña WebView activa.';
    final activeUrl = (await ctrl.getUrl())?.toString() ?? _activeUrlSource?.call() ?? '';
    if (activeUrl.isNotEmpty && !BrowserSecurityFirewall.isAllowedUrl(activeUrl)) {
      return '[browser.extract_structured:blocked] Origen bloqueado por BrowserSecurityFirewall.';
    }
    try {
      final raw = await ctrl.evaluateJavascript(
        source: BrowserDomAutomationScripts.extractStructuredScript,
      );
      if (raw == null || raw.toString().trim().isEmpty) {
        return '[browser.extract_structured] Sin datos estructurados.';
      }
      return raw.toString();
    } catch (e) {
      return '[browser.extract_structured:error] $e';
    }
  }

  /// Ejecuta JavaScript inspeccionable/asíncrono sobre el origen seguro permitido actual.
  Future<String> evalJs(ToolCall call) async {
    final ctrl = await _waitForController();
    if (ctrl == null) return '[browser.eval_js] No hay pestaña WebView activa.';
    final activeUrl = (await ctrl.getUrl())?.toString() ?? _activeUrlSource?.call() ?? '';
    if (activeUrl.isNotEmpty && !BrowserSecurityFirewall.isAllowedUrl(activeUrl)) {
      return '[browser.eval_js:blocked] Origen bloqueado por BrowserSecurityFirewall.';
    }
    final code = ((call.args?['code'] as String?) ?? call.textArg ?? '').trim();
    if (code.isEmpty) return '[browser.eval_js] Se requiere "code".';
    try {
      final res = await ctrl.callAsyncJavaScript(
        functionBody: 'return ${BrowserDomAutomationScripts.buildSafeEvalScript(code: code)}',
      );
      return '${res?.value ?? '{}'}';
    } catch (e) {
      return '[browser.eval_js:error] $e';
    }
  }

  /// Ejecuta una secuencia multi-paso determinista (`steps: [...]`, máx 20 pasos) en Nano Browser.
  Future<String> runFlow(ToolCall call) async {
    final rawSteps = call.args?['steps'];
    if (rawSteps is! List || rawSteps.isEmpty) {
      return '[browser.run_flow] Se requiere "steps" (lista JSON de acciones).';
    }
    final log = <String>[];
    final count = rawSteps.length.clamp(0, 20);
    for (var i = 0; i < count; i++) {
      final step = rawSteps[i];
      if (step is! Map) {
        log.add('Paso ${i + 1}: formato inválido.');
        break;
      }
      final action = '${step['action'] ?? step['tool'] ?? ''}'.trim().toLowerCase();
      final args = Map<String, Object?>.from(step.map((k, v) => MapEntry('$k', v)));
      final stepCall = ToolCall(
        tool: action,
        selector: args['selector'] as String?,
        text: (args['text'] ?? args['url'] ?? args['value']) as String?,
        args: args,
      );
      final out = await _dispatchFlowStep(action, stepCall, args);
      log.add('${i + 1}. [$action] $out');
      final lower = out.toLowerCase();
      if (lower.contains(':failed]') || lower.contains(':error]') || lower.contains(':blocked]') || lower.contains(':timeout]')) {
        break;
      }
      final waitMs = ((args['waitMs'] as num?)?.toInt() ?? 250).clamp(0, 4000);
      if (waitMs > 0 && i < count - 1) {
        await Future<void>.delayed(Duration(milliseconds: waitMs));
      }
    }
    return log.join('\n');
  }

  Future<String> _dispatchFlowStep(
    String action,
    ToolCall stepCall,
    Map<String, Object?> args,
  ) async {
    switch (action) {
      case 'navigate' || 'open' || 'browser.navigate' || 'browser.open':
        final url = '${args['url'] ?? stepCall.textArg ?? ''}'.trim();
        if (url.isEmpty) return '[browser.navigate:failed] Falta "url".';
        if (!BrowserSecurityFirewall.isAllowedUrl(url)) return '[browser.navigate:blocked] Origen bloqueado.';
        return _openUrlFallback != null ? _openUrlFallback(url) : '[browser.navigate:failed] No conectado.';
      case 'wait_for' || 'browser.wait_for':
        return waitFor(stepCall);
      case 'inspect_dom' || 'browser.inspect_dom':
        return inspectDom();
      case 'fill' || 'fill_form' || 'browser.fill_form':
        return fillForm(stepCall);
      case 'click' || 'browser.click':
        return clickElement(stepCall);
      case 'hover' || 'browser.hover':
        return hoverElement(stepCall);
      case 'press_key' || 'browser.press_key':
        return pressKey(stepCall);
      case 'scroll' || 'browser.scroll':
        return scrollPage(stepCall);
      case 'read_page' || 'browser.read_page':
        return readPage(stepCall);
      case 'extract_structured' || 'browser.extract_structured':
        return extractStructured(stepCall);
      default:
        return '[browser.run_flow:failed] Acción no soportada: $action';
    }
  }
}
