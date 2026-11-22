// browser_service_snapshot.dart — Modelos inmutables del Inspector DevTools.
//
// QUÉ HACE:
// Modela la captura completa de una pestaña web: tráfico de red, Service Workers,
// consola JS, árbol HTML/DOM, cookies, localStorage y sessionStorage.
//
// CÓMO FUNCIONA:
// Provee clases inmutables puras consumidas por [BrowserServiceInspector] y la UI.
//
// POR QUÉ:
// Mantiene `browser_service_inspector_script.dart` por debajo de 200 líneas (SRP).
library;

class BrowserServiceSnapshot {
  const BrowserServiceSnapshot({
    required this.pageHost,
    required this.resources,
    required this.serviceWorkers,
    this.consoleLogs = const [],
    this.htmlSource = '',
    this.domElementsCount = 0,
    this.cookies = '',
    this.localStorage = const {},
    this.sessionStorage = const {},
  });

  final String pageHost;
  final List<BrowserInspectedResource> resources;
  final List<String> serviceWorkers;
  final List<String> consoleLogs;
  final String htmlSource;
  final int domElementsCount;
  final String cookies;
  final Map<String, String> localStorage;
  final Map<String, String> sessionStorage;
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

  final String url, host, path, initiator, method;
  final int durationMs, transferBytes, status;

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
