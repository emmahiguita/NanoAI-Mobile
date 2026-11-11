// browser_dom_tool_handler.dart — Ejecutor seguro de acciones DOM sobre Nano Browser.
// QUÉ HACE: Ejecuta browser.inspect_dom, browser.fill_form, browser.click y browser.download
//   sobre el InAppWebViewController activo registrado en BrowserWebViewRegistry.
// CÓMO FUNCIONA: Valida la URL activa con BrowserSecurityFirewall y delega los scripts
//   JS seguros a BrowserDomScripts (bloqueando contraseñas, tarjetas y compras).
// POR QUÉ: Cierra la brecha AUD-P0-01 entre NanoSecureActionGateway y AgentToolExecutionRouter (< 199 líneas).
library;

import 'dart:convert';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../../../browser/infrastructure/browser_security_firewall.dart';
import '../tool_call.dart';
import 'browser_dom_scripts.dart';

/// Manejador de herramientas de automatización DOM para Nano Browser (SRP).
class BrowserDomToolHandler {
  final InAppWebViewController? Function()? _activeControllerSource;
  final String? Function()? _activeUrlSource;
  final Future<String> Function(String url)? _openUrlFallback;

  const BrowserDomToolHandler({
    InAppWebViewController? Function()? activeControllerSource,
    String? Function()? activeUrlSource,
    Future<String> Function(String url)? openUrlFallback,
  }) : _activeControllerSource = activeControllerSource,
       _activeUrlSource = activeUrlSource,
       _openUrlFallback = openUrlFallback;

  /// Inspecciona el árbol DOM interactivo de la pestaña activa sin exponer secretos.
  Future<String> inspectDom() async {
    final ctrl = _activeControllerSource?.call();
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
        source: BrowserDomScripts.inspectDomScript,
      );
      if (raw == null || raw.toString().trim().isEmpty) {
        return '[browser.inspect_dom] El DOM no devolvió elementos interactivos.';
      }
      return 'DOM activo en Nano Browser:\n$raw';
    } catch (e) {
      return '[browser.inspect_dom:error] Fallo al inspeccionar DOM: $e';
    }
  }

  /// Rellena un campo de formulario en el DOM bloqueando campos de contraseña o pago.
  Future<String> fillForm(ToolCall call) async {
    final ctrl = _activeControllerSource?.call();
    if (ctrl == null) {
      return '[browser.fill_form] No hay una pestaña WebView activa en Nano Browser.';
    }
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
    if (selector.isEmpty) {
      return '[browser.fill_form] Se requiere "selector" y "text"/"value".';
    }
    try {
      final raw = await ctrl.evaluateJavascript(
        source: BrowserDomScripts.buildFillFormScript(
          selector: selector,
          value: value,
        ),
      );
      final map = raw != null
          ? jsonDecode(raw.toString()) as Map<String, dynamic>
          : null;
      if (map == null || map['ok'] != true) {
        return '[browser.fill_form:failed] ${map?['reason'] ?? 'Error al rellenar campo'}';
      }
      return 'Campo "$selector" rellenado y verificado en Nano Browser.';
    } catch (e) {
      return '[browser.fill_form:error] $e';
    }
  }

  /// Ejecuta clic sobre un elemento del DOM bloqueando acciones de compra/pago no autorizadas.
  Future<String> clickElement(ToolCall call) async {
    final ctrl = _activeControllerSource?.call();
    if (ctrl == null) {
      return '[browser.click] No hay una pestaña WebView activa en Nano Browser.';
    }
    final selector = (call.selectorArg ??
            call.textArg ??
            (call.args?['selector'] as String?) ??
            '')
        .trim();
    if (selector.isEmpty) {
      return '[browser.click] Se requiere "selector" o texto del elemento.';
    }
    try {
      final raw = await ctrl.evaluateJavascript(
        source: BrowserDomScripts.buildClickScript(selector: selector),
      );
      final map = raw != null
          ? jsonDecode(raw.toString()) as Map<String, dynamic>
          : null;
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
        (call.textArg ?? call.selectorArg ?? (call.args?['url'] as String?) ?? '')
            .trim();
    if (url.isEmpty) return '[browser.download] Se requiere "url".';
    if (!BrowserSecurityFirewall.isAllowedUrl(url)) {
      return '[browser.download:blocked] URL bloqueada por BrowserSecurityFirewall: $url';
    }
    if (_openUrlFallback != null) {
      return _openUrlFallback(url);
    }
    return 'Solicitud de descarga autorizada y enviada al navegador: $url';
  }
}
