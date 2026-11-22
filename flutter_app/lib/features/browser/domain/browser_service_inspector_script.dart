import 'dart:convert';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Snapshot en tiempo real de servicios web, APIs (fetch/XHR), consola JS y Service Workers.
class BrowserServiceSnapshot {
  const BrowserServiceSnapshot({
    required this.pageHost,
    required this.resources,
    required this.serviceWorkers,
    this.consoleLogs = const [],
  });

  final String pageHost;
  final List<BrowserInspectedResource> resources;
  final List<String> serviceWorkers;
  final List<String> consoleLogs;
}

class BrowserInspectedResource {
  const BrowserInspectedResource({
    required this.url,
    required this.host,
    required this.path,
    required this.initiator,
    required this.durationMs,
    required this.transferBytes,
    this.method = '',
    this.status = 0,
  });

  final String url;
  final String host;
  final String path;
  final String initiator;
  final int durationMs;
  final int transferBytes;
  final String method;
  final int status;

  bool get isApi =>
      method.isNotEmpty ||
      initiator == 'fetch' ||
      initiator == 'xmlhttprequest' ||
      path.contains('/api/') ||
      path.contains('/graphql');

  bool get isExecutable => RegExp(
        r'\.(apk|exe|msi|bat|sh|dmg)(\?|$)',
        caseSensitive: false,
      ).hasMatch(url);
}

/// Interceptor estilo Eruda (`window.__nanoDevTools`) + extractor de red, consola y workers.
abstract final class BrowserServiceInspector {
  /// Se inyecta en `AT_DOCUMENT_START` para capturar method/status HTTP y errores JS en vivo.
  static const String interceptorScript = r'''
  (() => {
    if (window.__nanoDevTools) return;
    const reqs = [], logs = [];
    const pushReq = r => { if (reqs.length >= 100) reqs.shift(); reqs.push(r); };
    const pushLog = (lvl, msg) => {
      if (logs.length >= 60) logs.shift();
      logs.push('[' + lvl + '] ' + String(msg).slice(0, 240));
    };
    window.__nanoDevTools = { reqs, logs };

    const origFetch = window.fetch;
    if (typeof origFetch === 'function') {
      window.fetch = async function(...args) {
        const t0 = Date.now();
        const input = args[0], init = args[1] || {};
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

    const origOpen = XMLHttpRequest.prototype.open;
    const origSend = XMLHttpRequest.prototype.send;
    XMLHttpRequest.prototype.open = function(method, url) {
      this.__nanoM = String(method || 'GET').toUpperCase();
      this.__nanoU = String(url || '');
      return origOpen.apply(this, arguments);
    };
    XMLHttpRequest.prototype.send = function() {
      const t0 = Date.now();
      this.addEventListener('loadend', () => {
        pushReq({ url: this.__nanoU || '', initiator: 'xmlhttprequest', method: this.__nanoM || 'GET', status: this.status || 0, duration: Date.now() - t0, size: 0 });
      }, { once: true });
      return origSend.apply(this, arguments);
    };

    for (const lvl of ['error', 'warn']) {
      const orig = console[lvl];
      if (typeof orig === 'function') {
        console[lvl] = function(...a) {
          try { pushLog(lvl.toUpperCase(), a.map(x => typeof x === 'object' ? JSON.stringify(x) : String(x)).join(' ')); } catch (_) {}
          return orig.apply(this, a);
        };
      }
    }
    window.addEventListener('error', e => pushLog('ERR', e.message || 'Runtime error'));
  })();
  ''';

  static const String _script = r'''
(async function() {
  try {
    var dt = window.__nanoDevTools || { reqs: [], logs: [] };
    var resources = dt.reqs.slice().reverse();
    var entries = (performance && performance.getEntriesByType) ? performance.getEntriesByType('resource') : [];
    for (var i = 0; i < entries.length && resources.length < 220; i++) {
      var e = entries[i];
      if (!e || !e.name) continue;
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
    return JSON.stringify({ host: location.hostname || '', resources: resources, serviceWorkers: sw, logs: dt.logs || [] });
  } catch (_) {
    return JSON.stringify({ host: '', resources: [], serviceWorkers: [], logs: [] });
  }
})();
''';

  static Future<BrowserServiceSnapshot?> capture(
    InAppWebViewController controller,
  ) async {
    try {
      final raw = await controller.callAsyncJavaScript(functionBody: 'return $_script');
      final value = raw?.value;
      final decoded = value is String ? jsonDecode(value) : value;
      if (decoded is! Map) return null;
      final rawList = (decoded['resources'] as List?) ?? const [];
      final resources = <BrowserInspectedResource>[];
      final base = '${decoded['host'] ?? ''}'.toLowerCase();
      for (final item in rawList) {
        if (item is! Map) continue;
        final url = '${item['url'] ?? ''}';
        final uri = Uri.tryParse(url);
        final host = (uri != null && uri.host.isNotEmpty) ? uri.host.toLowerCase() : base;
        if (host.isEmpty) continue;
        resources.add(
          BrowserInspectedResource(
            url: url,
            host: host,
            path: (uri == null || uri.path.isEmpty) ? url : uri.path,
            initiator: '${item['initiator'] ?? 'other'}'.toLowerCase(),
            durationMs: (item['duration'] as num?)?.toInt() ?? 0,
            transferBytes: (item['size'] as num?)?.toInt() ?? 0,
            method: '${item['method'] ?? ''}',
            status: (item['status'] as num?)?.toInt() ?? 0,
          ),
        );
      }
      final swList = ((decoded['serviceWorkers'] as List?) ?? const []).map((e) => '$e').where((e) => e.isNotEmpty).toList();
      final logList = ((decoded['logs'] as List?) ?? const []).map((e) => '$e').where((e) => e.isNotEmpty).toList();
      return BrowserServiceSnapshot(
        pageHost: base,
        resources: resources,
        serviceWorkers: swList,
        consoleLogs: logList,
      );
    } catch (_) {
      return null;
    }
  }
}
