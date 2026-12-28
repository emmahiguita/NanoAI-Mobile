// browser_devtools_telemetry_ingest.part.dart — Ingesta en tiempo real (Nativo + JS).
//
// QUÉ HACE:
// Procesa intercepciones HTTP nativas (`shouldInterceptRequest`), errores de red/HTTP
// de subrecursos, consola nativa Chromium/WebKit y eventos `nanoDevToolsEvent` JS.
//
// CÓMO FUNCIONA:
// Extiende [BrowserDevToolsTelemetry] fusionando cabeceras nativas y métricas JS sin duplicar.
//
// POR QUÉ EXISTE:
// Separa la ingesta de eventos de la gestión de estado acoplado por SRP (< 199 líneas).

part of 'browser_devtools_telemetry.dart';

extension BrowserDevToolsTelemetryIngest on BrowserDevToolsTelemetry {
  void _emitIfVisible() {
    if (isCaptureActive) _scheduleEmit();
  }

  /// Registra mensajes nativos de consola del motor (`onConsoleMessage`: CORS, CSP, sintaxis).
  void onNativeConsoleMessage({
    required String tabId,
    required String level,
    required String message,
    String source = '',
  }) {
    if (_disposed || !isCaptureActive) return;
    final l = _ledger(tabId);
    final trimmed = message.trim();
    if (trimmed.isEmpty) return;
    if (l.console.isNotEmpty && l.console.last.message == trimmed) return;
    if (l.console.length >= BrowserDevToolsTelemetry._maxConsole) {
      l.console.removeAt(0);
    }
    l.console.add(BrowserConsoleEntry(
      level: level.toUpperCase(),
      message: trimmed,
      source: source,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
    ));
    _emitIfVisible();
  }

  /// Registra intercepciones nativas (`shouldInterceptRequest`) incluyendo bloqueos reales.
  void onNativeRequestIntercepted({
    required String tabId,
    required String url,
    required String method,
    required String initiator,
    Map<String, String>? headers,
    String blockedReason = '',
  }) {
    if (_disposed || !isCaptureActive) return;
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return;
    final l = _ledger(tabId);
    final cleanHeaders = headers ?? const <String, String>{};
    if (cleanHeaders.isNotEmpty) {
      if (l.nativeHeadersByUrl.length >= 160) {
        l.nativeHeadersByUrl.remove(l.nativeHeadersByUrl.keys.first);
      }
      l.nativeHeadersByUrl[url] = cleanHeaders;
    }
    final existingId = l.latestIdByUrl[url];
    if (existingId != null && l.byId.containsKey(existingId)) {
      l.byId[existingId] = l.byId[existingId]!.mergeWith(
        method: method,
        initiator: initiator,
        requestHeaders: cleanHeaders,
        status: blockedReason.isNotEmpty ? -1 : null,
        isPending: blockedReason.isNotEmpty ? false : null,
        blockedReason: blockedReason,
      );
      _emitIfVisible();
      return;
    }
    if (blockedReason.isNotEmpty ||
        (initiator != 'xmlhttprequest' && initiator != 'other')) {
      final off = DateTime.now().difference(l.navStart).inMilliseconds.clamp(0, 3600000);
      _upsertResource(
        tabId,
        BrowserInspectedResource(
          id: 'nat_${_nextResourceSeq++}_${url.hashCode.abs()}',
          url: url,
          host: uri.host.toLowerCase(),
          path: uri.path.isEmpty ? '/' : uri.path,
          query: uri.query,
          initiator: initiator,
          method: method.toUpperCase(),
          // Sin simular 200: queda pendiente hasta perf_res/req_end o fallo.
          status: blockedReason.isNotEmpty ? -1 : 0,
          isPending: blockedReason.isEmpty,
          startOffsetMs: off, durationMs: 0, transferBytes: 0,
          blockedReason: blockedReason, requestHeaders: cleanHeaders,
        ),
      );
      _emitIfVisible();
    }
  }

  /// Actualiza códigos de error HTTP/red reales en subrecursos y documento principal.
  void onNativeNetworkFailure({
    required String tabId,
    required String url,
    required String method,
    required int statusCode,
    required String reason,
  }) {
    if (_disposed || !isCaptureActive) return;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) return;
    final l = _ledger(tabId);
    final existingId = l.latestIdByUrl[url];
    if (existingId != null && l.byId.containsKey(existingId)) {
      l.byId[existingId] = l.byId[existingId]!.mergeWith(
        status: statusCode,
        isPending: false,
        responsePreview: reason,
      );
    } else {
      final off = DateTime.now().difference(l.navStart).inMilliseconds.clamp(0, 3600000);
      _upsertResource(
        tabId,
        BrowserInspectedResource(
          id: 'err_${DateTime.now().microsecondsSinceEpoch}',
          url: url,
          host: uri.host.toLowerCase(),
          path: uri.path.isEmpty ? '/' : uri.path,
          query: uri.query,
          initiator: 'network',
          method: method,
          status: statusCode,
          startOffsetMs: off,
          durationMs: 0,
          transferBytes: 0,
          responsePreview: reason,
          requestHeaders: l.nativeHeadersByUrl[url] ?? const {},
        ),
      );
    }
    _emitIfVisible();
  }

  /// Procesa eventos en tiempo real emitidos por [BrowserDevToolsJsProbe].
  void onJsEvent(String tabId, Map<dynamic, dynamic> ev) {
    if (!isCaptureActive) return;
    final type = '${ev['type'] ?? ''}';
    if (type == 'console') {
      onNativeConsoleMessage(
        tabId: tabId, level: '${ev['level'] ?? 'LOG'}',
        message: '${ev['message'] ?? ''}', source: '${ev['source'] ?? ''}',
      );
      return;
    }
    if (type == 'element_picked' && ev['element'] is Map) {
      setSelectedElement(tabId, BrowserInspectedElement.fromJson(ev['element'] as Map));
      return;
    }
    if (type != 'req_start' && type != 'req_end' && type != 'perf_res') return;
    final url = '${ev['url'] ?? ''}', uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) return;
    final l = _ledger(tabId);
    Map<String, String> toHdr(dynamic m) =>
        m is Map ? m.map((k, v) => MapEntry('$k', '$v')) : const {};
    final rawId = '${ev['id'] ?? url}', natId = l.latestIdByUrl[url];
    final targetId = l.byId.containsKey(rawId)
        ? rawId
        : ((type == 'perf_res' && natId != null) ? natId : rawId);
    final reqHdr = {...?l.nativeHeadersByUrl[url], ...toHdr(ev['reqHeaders'])};
    final base = l.byId[targetId] ??
        BrowserInspectedResource(
          id: targetId, url: url, host: uri.host.toLowerCase(),
          path: uri.path.isEmpty ? '/' : uri.path, query: uri.query,
          initiator: '${ev['initiator'] ?? 'other'}', method: '${ev['method'] ?? 'GET'}',
          status: type == 'perf_res' ? 200 : 0,
          startOffsetMs: (ev['startOff'] as num?)?.toInt() ?? 0,
          durationMs: 0, transferBytes: 0, isPending: type == 'req_start',
        );
    final rawStatus = (ev['status'] as num?)?.toInt();
    final resolvedStatus = type == 'perf_res'
        ? ((rawStatus != null && rawStatus > 0) ? rawStatus : (base.status > 0 ? base.status : 200))
        : rawStatus;
    _upsertResource(
      tabId,
      base.mergeWith(
        method: '${ev['method'] ?? ''}', initiator: '${ev['initiator'] ?? ''}',
        status: resolvedStatus, mimeType: '${ev['mime'] ?? ''}',
        protocol: '${ev['protocol'] ?? ''}', durationMs: (ev['duration'] as num?)?.toInt(),
        transferBytes: (ev['size'] as num?)?.toInt(), isPending: type == 'req_start',
        requestHeaders: reqHdr, responseHeaders: toHdr(ev['resHeaders']),
        requestBody: '${ev['reqBody'] ?? ''}', responsePreview: '${ev['preview'] ?? ''}',
      ),
    );
    _emitIfVisible();
  }
}
