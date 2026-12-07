// browser_dom_tool_handler.dart — Ejecutor seguro de automatización DOM y Red en Nano Browser.
// QUÉ HACE: Ejecuta `browser.inspect_dom`, `browser.wait_for`, `browser.fill_form`,
//   `browser.click`, `browser.download`, `browser.list_tabs` y enlaza `browser_dom_nav_actions.part.dart`.
// CÓMO FUNCIONA: Valida orígenes con [BrowserSecurityFirewall] y opera sobre el controlador
//   real registrado en `BrowserWebViewRegistry` sin acoplarse a widgets de presentación.
// POR QUÉ EXISTE: Provee automatización completa, gobernable y real del navegador (< 199 líneas).
library;

import 'dart:convert';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../../../browser/application/browser_security_auditor.dart';
import '../../../../browser/infrastructure/browser_security_firewall.dart';
import '../tool_call.dart';
import '../../../../browser/domain/browser_dom_automation_scripts.dart';
import 'browser_dom_scripts.dart';
import 'browser_download_verifier.dart';

part 'browser_dom_automation_actions.part.dart';
part 'browser_dom_nav_actions.part.dart';

/// Manejador de herramientas de automatización DOM, navegación y DevTools (SRP).
class BrowserDomToolHandler {
  final InAppWebViewController? Function()? _activeControllerSource;
  final String? Function()? _activeUrlSource;
  final List<Map<String, Object?>> Function()? _tabsSource;
  final Future<String> Function(String url)? _openUrlFallback;
  final Future<String> Function(String url)? _fetchUrlFallback;
  final bool Function(String target)? _selectTabCallback;
  final bool Function(String? target)? _closeTabCallback;
  final Future<String> Function()? _inspectServicesCallback;
  final Future<String> Function(String library, String query)? _queryPc7Callback;

  const BrowserDomToolHandler({
    InAppWebViewController? Function()? activeControllerSource,
    String? Function()? activeUrlSource,
    List<Map<String, Object?>> Function()? tabsSource,
    Future<String> Function(String url)? openUrlFallback,
    Future<String> Function(String url)? fetchUrlFallback,
    bool Function(String target)? selectTabCallback,
    bool Function(String? target)? closeTabCallback,
    Future<String> Function()? inspectServicesCallback,
    Future<String> Function(String library, String query)? queryPc7Callback,
  }) : _activeControllerSource = activeControllerSource,
       _activeUrlSource = activeUrlSource,
       _tabsSource = tabsSource,
       _openUrlFallback = openUrlFallback,
       _fetchUrlFallback = fetchUrlFallback,
       _selectTabCallback = selectTabCallback,
       _closeTabCallback = closeTabCallback,
       _inspectServicesCallback = inspectServicesCallback,
       _queryPc7Callback = queryPc7Callback;

  /// Espera brevemente a que el WebView recién abierto registre su controlador nativo.
  Future<InAppWebViewController?> _waitForController() async {
    var ctrl = _activeControllerSource?.call();
    if (ctrl != null) return ctrl;
    for (var i = 0; i < 12; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      ctrl = _activeControllerSource?.call();
      if (ctrl != null) return ctrl;
    }
    return null;
  }

  /// Inspecciona el árbol DOM interactivo de la pestaña activa sin exponer secretos.
  Future<String> inspectDom() async {
    final ctrl = await _waitForController();
    final activeUrl = _activeUrlSource?.call() ?? '';
    if (ctrl == null) {
      return '[browser.inspect_dom] No hay una pestaña WebView inicializada en Nano Browser'
          '${activeUrl.isNotEmpty ? ' (URL en modelo: $activeUrl)' : ''}. '
          'Abre primero una página con @url <enlace> o browser.navigate.';
    }
    if (activeUrl.isNotEmpty && !BrowserSecurityFirewall.isAllowedUrl(activeUrl)) {
      return '[browser.inspect_dom:blocked] Origen bloqueado por BrowserSecurityFirewall: $activeUrl';
    }
    try {
      final raw = await ctrl.evaluateJavascript(
        source: BrowserDomAutomationScripts.inspectInteractiveDeepScript,
      );
      if (raw == null || raw.toString().trim().isEmpty) {
        return '[browser.inspect_dom] El DOM no devolvió elementos interactivos.';
      }
      return 'DOM activo en Nano Browser:\n$raw';
    } catch (e) {
      return '[browser.inspect_dom:error] Fallo al inspeccionar DOM: $e';
    }
  }

  /// Espera de forma determinista a que un selector sea visible en la pestaña activa.
  Future<String> waitFor(ToolCall call) async {
    final ctrl = await _waitForController();
    if (ctrl == null) return '[browser.wait_for] No hay pestaña WebView activa.';
    final selector =
        (call.selectorArg ?? (call.args?['selector'] as String?) ?? '').trim();
    if (selector.isEmpty) return '[browser.wait_for] Se requiere "selector".';
    final maxMs = ((call.args?['timeoutMs'] as num?)?.toInt() ?? 5000).clamp(500, 10000);
    final deadline = DateTime.now().add(Duration(milliseconds: maxMs));
    final script = BrowserDomScripts.buildWaitForScript(selector: selector);
    while (DateTime.now().isBefore(deadline)) {
      try {
        final raw = await ctrl.evaluateJavascript(source: script);
        final decoded = raw is String ? jsonDecode(raw) : raw;
        if (decoded is Map && decoded['found'] == true) {
          return '[browser.wait_for] Elemento "$selector" visible en ${decoded['url'] ?? ''}.';
        }
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return '[browser.wait_for:timeout] No apareció "$selector" en ${maxMs}ms.';
  }

  /// Rellena un campo controlado o `<select>` bloqueando contraseñas y tarjetas.
  Future<String> fillForm(ToolCall call) async {
    final ctrl = await _waitForController();
    if (ctrl == null) return '[browser.fill_form] No hay pestaña WebView activa.';
    final activeUrl = _activeUrlSource?.call() ?? '';
    if (activeUrl.isNotEmpty && !BrowserSecurityFirewall.isAllowedUrl(activeUrl)) {
      return '[browser.fill_form:blocked] Origen bloqueado por BrowserSecurityFirewall.';
    }
    final selector =
        (call.selectorArg ?? (call.args?['selector'] as String?) ?? '').trim();
    final value = (call.textArg ??
            (call.args?['value'] as String?) ??
            (call.args?['text'] as String?) ??
            '')
        .trim();
    if (selector.isEmpty) return '[browser.fill_form] Se requiere "selector".';
    try {
      final raw = await ctrl.evaluateJavascript(
        source: BrowserDomScripts.buildFillFormScript(
          selector: selector,
          value: value,
          submit: call.args?['submit'] == true,
        ),
      );
      final map = raw != null ? jsonDecode(raw.toString()) as Map<String, dynamic> : null;
      if (map == null || map['ok'] != true) {
        return '[browser.fill_form:failed] ${map?['reason'] ?? 'Error al rellenar campo'}';
      }
      return 'Campo "$selector" rellenado y verificado en Nano Browser.';
    } catch (e) {
      return '[browser.fill_form:error] $e';
    }
  }

  /// Ejecuta clic sobre un elemento desplazándolo a vista y bloqueando pagos.
  Future<String> clickElement(ToolCall call) async {
    final ctrl = await _waitForController();
    if (ctrl == null) return '[browser.click] No hay pestaña WebView activa.';
    final activeUrl = _activeUrlSource?.call() ?? '';
    if (activeUrl.isNotEmpty && !BrowserSecurityFirewall.isAllowedUrl(activeUrl)) {
      return '[browser.click:blocked] Origen bloqueado por BrowserSecurityFirewall.';
    }
    final selector =
        (call.selectorArg ?? call.textArg ?? (call.args?['selector'] as String?) ?? '').trim();
    if (selector.isEmpty) return '[browser.click] Se requiere "selector" o texto.';
    try {
      final raw = await ctrl.evaluateJavascript(
        source: BrowserDomScripts.buildClickScript(selector: selector),
      );
      final map = raw != null ? jsonDecode(raw.toString()) as Map<String, dynamic> : null;
      if (map == null || map['ok'] != true) {
        return '[browser.click:failed] ${map?['reason'] ?? 'No se pudo hacer clic'}';
      }
      return 'Clic ejecutado en Nano Browser sobre "${map['label']}".';
    } catch (e) {
      return '[browser.click:error] $e';
    }
  }

  /// Valida y gestiona una solicitud de descarga desde el navegador integrado.
  Future<String> downloadUrl(ToolCall call) async {
    final url =
        (call.textArg ?? call.selectorArg ?? (call.args?['url'] as String?) ?? '').trim();
    if (url.isEmpty) return '[browser.download] Se requiere "url".';
    if (!BrowserSecurityFirewall.isAllowedUrl(url)) {
      return '[browser.download:blocked] URL bloqueada por BrowserSecurityFirewall: $url';
    }
    final meta = await BrowserDownloadVerifier.inspect(url);
    if (_openUrlFallback != null) await _openUrlFallback(url);
    return BrowserDownloadVerifier.formatSummary(url, meta);
  }

  /// Expone el controlador activo para inspección de red/consola en tiempo real.
  Future<InAppWebViewController?> activeController() => _waitForController();

  /// Lista las pestañas abiertas y su estado en formato JSON estructurado.
  Future<String> listTabs() async {
    final tabs = _tabsSource?.call();
    if (tabs == null || tabs.isEmpty) {
      final activeUrl = _activeUrlSource?.call() ?? '';
      return activeUrl.isEmpty
          ? '[browser.list_tabs] No hay pestañas abiertas en Nano Browser.'
          : 'Pestaña activa en Nano Browser: $activeUrl';
    }
    return jsonEncode({'tabs': tabs});
  }
}
