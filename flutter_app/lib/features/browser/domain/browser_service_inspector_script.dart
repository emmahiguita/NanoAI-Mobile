// browser_service_inspector_script.dart — Controlador DevTools real para WebView.
// QUÉ HACE: Extrae el árbol DOM vivo, cookies nativas (`HttpOnly`/`Secure`), `localStorage`,
//   `sessionStorage`, Service Workers, librerías web (PC7), edición CSS en vivo y REPL JS.
// CÓMO FUNCIONA: Combina [BrowserDevToolsJsProbe], [BrowserDevToolsDomSnapshotScript] y
//   `CookieManager` nativo de `flutter_inappwebview`.
// POR QUÉ EXISTE: Provee inspección DevTools 100% real y sin simulaciones (< 199 líneas).
library;

import 'dart:convert';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'browser_devtools_dom_snapshot_script.dart';
import 'browser_devtools_js_probe.dart';
import 'browser_service_snapshot.dart';

export 'browser_devtools_js_probe.dart';
export 'browser_service_snapshot.dart';

abstract final class BrowserServiceInspector {
  static const String scriptGroup = BrowserDevToolsJsProbe.scriptGroup;
  static const String interceptorScript = BrowserDevToolsJsProbe.interceptorScript;

  /// Captura snapshot completo combinando flujos vivos, DOM jerárquico y CookieManager nativo.
  static Future<BrowserServiceSnapshot?> capture(
    InAppWebViewController controller, {
    String? pageUrl,
    List<BrowserInspectedResource> liveResources = const [],
    List<BrowserConsoleEntry> liveConsole = const [],
    bool isIsolatedProfile = false,
  }) async {
    try {
      final raw = await controller.callAsyncJavaScript(
        functionBody: 'return ${BrowserDevToolsDomSnapshotScript.source}',
      );
      final decoded = raw?.value is String ? jsonDecode(raw!.value as String) : raw?.value;
      if (decoded is! Map) return null;
      final baseHost = '${decoded['host'] ?? ''}'.toLowerCase();
      final effectiveUrl = (pageUrl != null && pageUrl.startsWith('http'))
          ? pageUrl
          : '${decoded['href'] ?? ''}';
      final merged = <String, BrowserInspectedResource>{
        for (final r in liveResources) '${r.method}|${r.url}': r,
      };
      for (final item in (decoded['reqs'] as List?) ?? const []) {
        if (item is! Map) continue;
        final url = '${item['url'] ?? ''}', m = '${item['method'] ?? ''}', key = '$m|$url';
        if (url.isEmpty || merged.containsKey(key)) continue;
        final uri = Uri.tryParse(url);
        merged[key] = BrowserInspectedResource(
          id: '${item['id'] ?? key}', url: url,
          host: (uri != null && uri.host.isNotEmpty) ? uri.host.toLowerCase() : baseHost,
          path: (uri == null || uri.path.isEmpty) ? url : uri.path, query: uri?.query ?? '',
          initiator: '${item['initiator'] ?? 'other'}', method: m,
          status: (item['status'] as num?)?.toInt() ?? 0, mimeType: '${item['mime'] ?? ''}',
          durationMs: (item['duration'] as num?)?.toInt() ?? 0,
          transferBytes: (item['size'] as num?)?.toInt() ?? 0,
          responsePreview: '${item['preview'] ?? ''}', requestBody: '${item['reqBody'] ?? ''}',
        );
      }
      final nativeCookies = <BrowserCookieEntry>[];
      if (effectiveUrl.startsWith('http') && !isIsolatedProfile) {
        try {
          final list = await CookieManager.instance().getCookies(
            url: WebUri(effectiveUrl),
            webViewController: controller,
          );
          for (final c in list) {
            nativeCookies.add(BrowserCookieEntry(
              name: c.name, value: '${c.value ?? ''}', domain: c.domain ?? baseHost,
              path: c.path ?? '/', isHttpOnly: c.isHttpOnly ?? false,
              isSecure: c.isSecure ?? false, sameSite: c.sameSite?.toNativeValue() ?? '',
            ));
          }
        } catch (_) {}
      } else if (isIsolatedProfile) {
        // En MULTI_PROFILE CookieManager.instance() apunta al perfil Default; usamos document.cookie aislado.
        for (final pair in '${decoded['cookies'] ?? ''}'.split(';')) {
          final eq = pair.indexOf('=');
          if (eq <= 0) continue;
          nativeCookies.add(BrowserCookieEntry(
            name: pair.substring(0, eq).trim(), value: pair.substring(eq + 1).trim(),
            domain: baseHost, path: '/', isHttpOnly: false,
            isSecure: effectiveUrl.startsWith('https'), sameSite: '',
          ));
        }
      }
      final nodes = <BrowserDomNodeSummary>[];
      for (final n in (decoded['domNodes'] as List?) ?? const []) {
        if (n is! Map) continue;
        nodes.add(BrowserDomNodeSummary(
          selector: '${n['selector'] ?? 'html'}', tag: '${n['tag'] ?? 'div'}',
          depth: (n['depth'] as num?)?.toInt() ?? 0, id: '${n['id'] ?? ''}',
          classes: '${n['classes'] ?? ''}', attrsSummary: '${n['attrs'] ?? ''}',
          textPreview: '${n['text'] ?? ''}', childCount: (n['children'] as num?)?.toInt() ?? 0,
        ));
      }
      Map<String, String> strMap(dynamic m) =>
          m is Map ? m.map((k, v) => MapEntry('$k', '$v')) : const {};
      final jsLogs = ((decoded['logs'] as List?) ?? const [])
          .map((e) => '$e')
          .where((e) => e.isNotEmpty)
          .toList();
      return BrowserServiceSnapshot(
        pageHost: baseHost, resources: merged.values.toList(),
        serviceWorkers: ((decoded['sw'] as List?) ?? const []).map((e) => '$e').toList(),
        cacheNames: ((decoded['caches'] as List?) ?? const []).map((e) => '$e').toList(),
        detectedLibraries: ((decoded['libs'] as List?) ?? const []).map((e) => '$e').toList(),
        consoleEntries: liveConsole,
        consoleLogs: liveConsole.isNotEmpty
            ? liveConsole.map((e) => e.formattedLine).toList()
            : jsLogs,
        domNodes: nodes, htmlSource: '${decoded['html'] ?? ''}',
        domElementsCount: (decoded['domCount'] as num?)?.toInt() ?? 0,
        cookies: '${decoded['cookies'] ?? ''}', nativeCookies: nativeCookies,
        localStorage: strMap(decoded['ls']), sessionStorage: strMap(decoded['ss']),
      );
    } catch (_) {
      return null;
    }
  }

  /// Activa o desactiva el selector táctil de elementos en vivo sobre la página web.
  static Future<bool> setPickerMode(InAppWebViewController ctrl, bool enabled) async {
    final res = await ctrl.evaluateJavascript(
      source: 'window.__nanoDevTools?.setPicker(${enabled ? 'true' : 'false'}) ?? false;',
    );
    return res == true;
  }

  /// Activa o silencia la sonda DevTools (IPC + PerformanceObserver) en la página viva.
  static Future<void> setProbeActive(InAppWebViewController ctrl, bool active) async {
    try {
      await ctrl.evaluateJavascript(
        source: 'window.__nanoDevTools?.setActive?.(${active ? 'true' : 'false'});',
      );
    } catch (_) {}
  }

  /// Resalta un selector CSS en la página viva y devuelve su Box Model + Computed Styles.
  static Future<BrowserInspectedElement?> inspectSelector(
    InAppWebViewController ctrl,
    String selector,
  ) async {
    final raw = await ctrl.callAsyncJavaScript(
      functionBody: 'return JSON.stringify(window.__nanoDevTools?.highlight(${jsonEncode(selector)}) || null);',
    );
    final val = raw?.value is String ? jsonDecode(raw!.value as String) : raw?.value;
    return val is Map ? BrowserInspectedElement.fromJson(val) : null;
  }

  /// Edita estilos CSS inline o texto de un elemento real directamente sobre el DOM vivo.
  static Future<BrowserInspectedElement?> applyElementMutation(
    InAppWebViewController ctrl, {
    required String selector,
    String? inlineStyle,
    String? innerText,
  }) async {
    final raw = await ctrl.callAsyncJavaScript(functionBody: '''
      const el = document.querySelector(${jsonEncode(selector)});
      if (!el) return null;
      ${inlineStyle != null ? 'el.style.cssText = ${jsonEncode(inlineStyle)};' : ''}
      ${innerText != null ? 'el.innerText = ${jsonEncode(innerText)};' : ''}
      return JSON.stringify(window.__nanoDevTools?.inspectEl(el) || null);
    ''');
    final val = raw?.value is String ? jsonDecode(raw!.value as String) : raw?.value;
    return val is Map ? BrowserInspectedElement.fromJson(val) : null;
  }

  /// Ejecuta JavaScript síncrono o asíncrono (`await`) en vivo; devuelve texto si no se emitió por bridge.
  static Future<({bool bridged, String output})> evalJs(
    InAppWebViewController ctrl,
    String code,
  ) async {
    try {
      final safe = jsonEncode(code);
      final raw = await ctrl.callAsyncJavaScript(functionBody: '''
        try {
          const fn = new Function('return (async () => { return (' + $safe + '); })()');
          let r; try { r = await fn(); } catch (_) { r = (0, eval)($safe); }
          const out = (typeof r === 'object' && r !== null) ? JSON.stringify(r, null, 2) : String(r);
          const bridged = !!(window.__nanoDevTools && typeof window.__nanoDevTools.pushLog === 'function');
          if (bridged) window.__nanoDevTools.pushLog('EVAL', '> ' + $safe + ' => ' + out);
          return JSON.stringify({ bridged, out });
        } catch (e) {
          const err = String(e);
          const bridged = !!(window.__nanoDevTools && typeof window.__nanoDevTools.pushLog === 'function');
          if (bridged) window.__nanoDevTools.pushLog('ERROR', err);
          return JSON.stringify({ bridged, out: 'Error: ' + err });
        }
      ''');
      final decoded = raw?.value is String ? jsonDecode(raw!.value as String) : raw?.value;
      if (decoded is Map) {
        return (bridged: decoded['bridged'] == true, output: '${decoded['out'] ?? 'undefined'}');
      }
      return (bridged: false, output: '${raw?.value ?? 'undefined'}');
    } catch (e) {
      return (bridged: false, output: 'Error JS: $e');
    }
  }
}
