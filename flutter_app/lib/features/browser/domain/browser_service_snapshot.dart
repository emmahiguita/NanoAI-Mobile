// browser_service_snapshot.dart — Modelos inmutables del Inspector DevTools y Red en vivo.
//
// QUÉ HACE:
// Modela la captura completa de una pestaña web: peticiones de red en tiempo real con
// cabeceras/payload/respuesta/timing, consola JS + nativa, DOM vivo, cookies HttpOnly y stack PC7.
//
// CÓMO FUNCIONA:
// Provee clases inmutables puras consumidas por [BrowserDevToolsTelemetry], MCP y la UI,
// delegando clasificación, fusión y generación `curl` a `browser_inspected_resource_ext.part.dart`.
//
// POR QUÉ EXISTE:
// Centraliza contratos de red e inspección web profesional manteniendo SRP (< 199 líneas).
library;

import 'browser_devtools_element_model.dart';

export 'browser_devtools_element_model.dart';

part 'browser_inspected_resource_ext.part.dart';

class BrowserServiceSnapshot {
  const BrowserServiceSnapshot({
    required this.pageHost,
    required this.resources,
    required this.serviceWorkers,
    this.consoleLogs = const [],
    this.consoleEntries = const [],
    this.domNodes = const [],
    this.htmlSource = '',
    this.domElementsCount = 0,
    this.cookies = '',
    this.nativeCookies = const [],
    this.cacheNames = const [],
    this.detectedLibraries = const [],
    this.localStorage = const {},
    this.sessionStorage = const {},
  });

  final String pageHost;
  final List<BrowserInspectedResource> resources;
  final List<String> serviceWorkers;
  final List<String> consoleLogs;
  final List<BrowserConsoleEntry> consoleEntries;
  final List<BrowserDomNodeSummary> domNodes;
  final String htmlSource;
  final int domElementsCount;
  final String cookies;
  final List<BrowserCookieEntry> nativeCookies;
  final List<String> cacheNames;
  final List<String> detectedLibraries;
  final Map<String, String> localStorage;
  final Map<String, String> sessionStorage;
}

class BrowserInspectedResource {
  const BrowserInspectedResource({
    required this.id,
    required this.url,
    required this.host,
    required this.path,
    required this.initiator,
    required this.durationMs,
    required this.transferBytes,
    this.query = '',
    this.method = '',
    this.status = 0,
    this.mimeType = '',
    this.protocol = '',
    this.startOffsetMs = 0,
    this.isPending = false,
    this.blockedReason = '',
    this.requestHeaders = const {},
    this.responseHeaders = const {},
    this.requestBody = '',
    this.responsePreview = '',
  });

  final String id, url, host, path, query, initiator, method, mimeType, protocol;
  final String blockedReason, requestBody, responsePreview;
  final int startOffsetMs, durationMs, transferBytes, status;
  final bool isPending;
  final Map<String, String> requestHeaders;
  final Map<String, String> responseHeaders;

  bool get isBlocked => blockedReason.isNotEmpty || status == -1;
  bool get isError => isBlocked || status >= 400;

  bool get isApi =>
      initiator == 'fetch' ||
      initiator == 'xmlhttprequest' ||
      initiator == 'websocket' ||
      initiator == 'eventsource' ||
      path.contains('/api/') ||
      path.contains('/graphql');

  bool get isExecutable => RegExp(
        r'\.(apk|exe|msi|bat|sh|dmg)(\?|$)',
        caseSensitive: false,
      ).hasMatch(url);
}
