// browser_service_inspector_script.dart — Interceptor DevTools en vivo para WebView.
//
// QUÉ HACE:
// Captura en tiempo real tráfico HTTP (`fetch`/`XHR`), recursos de red, Service Workers,
// consola JS completa (`log`/`info`/`warn`/`error`), código HTML/DOM vivo, cookies,
// `localStorage` y `sessionStorage`, y permite ejecutar JavaScript interactivo.
//
// CÓMO FUNCIONA:
// Inyecta `window.__nanoDevTools` al inicio de cada documento y extrae snapshots
// estructurados mediante `callAsyncJavaScript` en [InAppWebViewController].
//
// POR QUÉ:
// Provee un inspector DevTools real para ver detrás de cualquier página web (< 200 líneas).
library;

import 'dart:convert';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'browser_service_snapshot.dart';

export 'browser_service_snapshot.dart';

abstract final class BrowserServiceInspector {
  /// Inyectado en `AT_DOCUMENT_START` para interceptar fetch, XHR y consola completa.
  static const String interceptorScript = r'''
  (() => {
    if (window.__nanoDevTools) return;
    const reqs = [], logs = [];
    const pushReq = r => { if (reqs.length >= 120) reqs.shift(); reqs.push(r); };
    const pushLog = (lvl, msg) => {
      if (logs.length >= 100) logs.shift();
      logs.push('[' + lvl + '] ' + String(msg).slice(0, 300));
    };
    window.__nanoDevTools = { reqs, logs, pushLog };
    const origFetch = window.fetch;
    if (typeof origFetch === 'function') {
      window.fetch = async function(...args) {
        const t0 = Date.now(), input = args[0], init = args[1] || {};
        const url = (typeof input === 'string') ? input : (input?.url || '');
        const method = String(init.method || input?.method || 'GET').toUpperCase();
        try {
          const res = await origFetch.apply(this, args);
          pushReq({ url: String(url), initiator: 'fetch', method, status: res.status || 0, duration: Date.now() - t0, size: 0 });
          return res;
        } catch (e) {
          pushReq({ url: String(url), initiator: 'fetch', method, status: 599, duration: Date.now() - t0, size: 0 });
          throw e;
        }
      };
    }
    const origOpen = XMLHttpRequest.prototype.open, origSend = XMLHttpRequest.prototype.send;
    XMLHttpRequest.prototype.open = function(m, u) { this.__nanoM = String(m || 'GET').toUpperCase(); this.__nanoU = String(u || ''); return origOpen.apply(this, arguments); };
    XMLHttpRequest.prototype.send = function() {
      const t0 = Date.now();
      this.addEventListener('loadend', () => {
        pushReq({ url: this.__nanoU || '', initiator: 'xmlhttprequest', method: this.__nanoM || 'GET', status: this.status || 0, duration: Date.now() - t0, size: 0 });
      }, { once: true });
      return origSend.apply(this, arguments);
    };
    for (const lvl of ['log', 'info', 'warn', 'error']) {
      const orig = console[lvl];
      if (typeof orig === 'function') {
        console[lvl] = function(...a) {
          try { pushLog(lvl.toUpperCase(), a.map(x => typeof x === 'object' ? JSON.stringify(x) : String(x)).join(' ')); } catch (_) {}
          return orig.apply(this, a);
        };
      }
    }
    window.addEventListener('error', e => pushLog('ERR', e.message || 'Runtime error'));
    window.addEventListener('unhandledrejection', e => pushLog('REJ', String(e.reason || 'Promise rejected')));
  })();
  ''';

  static const String _script = r'''
(async function() {
  try {
    var dt = window.__nanoDevTools || { reqs: [], logs: [] };
    var resources = dt.reqs.slice().reverse();
    var entries = (performance && performance.getEntriesByType) ? performance.getEntriesByType('resource') : [];
    for (var i = 0; i < entries.length && resources.length < 220; i++) {
      var e = entries[i]; if (!e || !e.name) continue;
      resources.push({ url: String(e.name), initiator: String(e.initiatorType || 'other'), method: '', status: 0, duration: Math.round(e.duration || 0), size: Math.round(e.transferSize || 0) });
    }
    var sw = [];
    if (navigator.serviceWorker && navigator.serviceWorker.getRegistrations) {
      try {
        var regs = await navigator.serviceWorker.getRegistrations();
        for (var j = 0; j < regs.length; j++) {
          var s = regs[j].active || regs[j].waiting || regs[j].installing;
          sw.push((regs[j].scope || '') + (s && s.scriptURL ? ' -> ' + s.scriptURL : ''));
        }
      } catch (_) {}
    }
    function readStore(st) {
      var out = {};
      try { for (var k = 0; k < st.length && k < 60; k++) { var key = st.key(k); out[key] = String(st.getItem(key) || '').slice(0, 260); } } catch (_) {}
      return out;
    }
    var html = document.documentElement ? document.documentElement.outerHTML.slice(0, 40000) : '';
    var domCount = document.querySelectorAll ? document.querySelectorAll('*').length : 0;
    return JSON.stringify({
      host: location.hostname || '', resources: resources, serviceWorkers: sw, logs: dt.logs || [],
      html: html, domCount: domCount, cookies: String(document.cookie || ''),
      ls: readStore(window.localStorage), ss: readStore(window.sessionStorage)
    });
  } catch (_) { return JSON.stringify({ host: '', resources: [], serviceWorkers: [], logs: [], html: '', domCount: 0, cookies: '', ls: {}, ss: {} }); }
})();
''';

  static Future<BrowserServiceSnapshot?> capture(InAppWebViewController controller) async {
    try {
      final raw = await controller.callAsyncJavaScript(functionBody: 'return $_script');
      final value = raw?.value;
      final decoded = value is String ? jsonDecode(value) : value;
      if (decoded is! Map) return null;
      final resources = <BrowserInspectedResource>[];
      final base = '${decoded['host'] ?? ''}'.toLowerCase();
      for (final item in (decoded['resources'] as List?) ?? const []) {
        if (item is! Map) continue;
        final url = '${item['url'] ?? ''}', uri = Uri.tryParse(url);
        final host = (uri != null && uri.host.isNotEmpty) ? uri.host.toLowerCase() : base;
        if (host.isEmpty) continue;
        resources.add(BrowserInspectedResource(
          url: url, host: host, path: (uri == null || uri.path.isEmpty) ? url : uri.path,
          initiator: '${item['initiator'] ?? 'other'}'.toLowerCase(),
          durationMs: (item['duration'] as num?)?.toInt() ?? 0,
          transferBytes: (item['size'] as num?)?.toInt() ?? 0,
          method: '${item['method'] ?? ''}', status: (item['status'] as num?)?.toInt() ?? 0,
        ));
      }
      Map<String, String> toStrMap(dynamic m) => m is Map ? m.map((k, v) => MapEntry('$k', '$v')) : const {};
      return BrowserServiceSnapshot(
        pageHost: base, resources: resources,
        serviceWorkers: ((decoded['serviceWorkers'] as List?) ?? const []).map((e) => '$e').where((e) => e.isNotEmpty).toList(),
        consoleLogs: ((decoded['logs'] as List?) ?? const []).map((e) => '$e').where((e) => e.isNotEmpty).toList(),
        htmlSource: '${decoded['html'] ?? ''}',
        domElementsCount: (decoded['domCount'] as num?)?.toInt() ?? 0,
        cookies: '${decoded['cookies'] ?? ''}',
        localStorage: toStrMap(decoded['ls']),
        sessionStorage: toStrMap(decoded['ss']),
      );
    } catch (_) { return null; }
  }

  /// Ejecuta JavaScript arbitrario en la pestaña activa y registra el resultado en consola.
  static Future<String> evalJs(InAppWebViewController controller, String code) async {
    try {
      final safe = jsonEncode(code);
      final raw = await controller.callAsyncJavaScript(
        functionBody: '''
          try {
            const r = (0, eval)($safe);
            const out = (typeof r === 'object') ? JSON.stringify(r, null, 2) : String(r);
            window.__nanoDevTools?.pushLog('EVAL', '> ' + $safe + ' => ' + out);
            return out;
          } catch (e) {
            window.__nanoDevTools?.pushLog('ERR', String(e));
            return 'Error: ' + e;
          }
        ''',
      );
      return '${raw?.value ?? 'undefined'}';
    } catch (e) {
      return 'Error ejecutando JS: $e';
    }
  }
}
