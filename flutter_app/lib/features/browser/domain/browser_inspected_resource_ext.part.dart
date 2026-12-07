// browser_inspected_resource_ext.part.dart — Clasificación de red, fusión y generador cURL.
//
// QUÉ HACE:
// Clasifica cada petición capturada en las categorías reales de DevTools (`doc`, `xhr`, `ws`,
// `js`, `css`, `media`, `blocked`), fusiona métricas nativas+JS y genera comandos `curl`.
//
// CÓMO FUNCIONA:
// Evalúa tipos específicos antes de `xhr` para evitar que el método `GET` de subrecursos
// nativos oculte scripts JS, CSS, documentos o medios MSE (YouTube `googlevideo.com`).
//
// POR QUÉ EXISTE:
// Mantiene `browser_service_snapshot.dart` enfocado en modelos de datos (< 199 líneas, SRP).

part of 'browser_service_snapshot.dart';

extension BrowserInspectedResourceX on BrowserInspectedResource {
  /// Categoría normalizada para los filtros rápidos estilo Chrome Network Tab.
  String get category {
    if (isBlocked) return 'blocked';
    final ini = initiator.toLowerCase();
    final mime = mimeType.toLowerCase();
    final lowerPath = path.toLowerCase();
    final lowerMethod = method.toUpperCase();
    if (ini == 'websocket' ||
        ini == 'eventsource' ||
        lowerMethod == 'WS' ||
        lowerMethod == 'SSE') {
      return 'ws';
    }
    if (ini == 'document' || ini == 'navigation' || mime.contains('text/html')) {
      return 'doc';
    }
    if (ini == 'script' ||
        mime.contains('javascript') ||
        lowerPath.endsWith('.js') ||
        lowerPath.endsWith('.mjs')) {
      return 'js';
    }
    if (ini == 'css' ||
        ini == 'link' ||
        ini == 'stylesheet' ||
        mime.contains('text/css') ||
        lowerPath.endsWith('.css')) {
      return 'css';
    }
    if (ini == 'img' ||
        ini == 'image' ||
        ini == 'media' ||
        ini == 'video' ||
        ini == 'audio' ||
        mime.startsWith('image/') ||
        mime.startsWith('video/') ||
        mime.startsWith('audio/') ||
        host.endsWith('googlevideo.com') ||
        lowerPath.contains('/videoplayback') ||
        RegExp(
          r'\.(mp4|webm|m3u8|m4s|mp3|m4a|aac|ogg|opus|wav|ts|png|jpe?g|gif|webp|svg|ico|avif)$',
        ).hasMatch(lowerPath)) {
      return 'media';
    }
    if (ini == 'fetch' ||
        ini == 'xmlhttprequest' ||
        ini == 'beacon' ||
        mime.contains('json') ||
        mime.contains('graphql') ||
        mime.contains('xml')) {
      return 'xhr';
    }
    return 'other';
  }

  /// Etiqueta corta de estado HTTP o de bloqueo para la tabla de red.
  String get statusBadge {
    if (isBlocked) return 'BLOQ';
    if (isPending) return 'PEND';
    if (status > 0) return '$status';
    return 'OK';
  }

  /// Fusiona cabeceras nativas y métricas JS en una nueva instancia sin duplicar filas.
  BrowserInspectedResource mergeWith({
    String? method,
    int? status,
    String? initiator,
    String? mimeType,
    String? protocol,
    int? durationMs,
    int? transferBytes,
    bool? isPending,
    String? blockedReason,
    Map<String, String>? requestHeaders,
    Map<String, String>? responseHeaders,
    String? requestBody,
    String? responsePreview,
  }) => BrowserInspectedResource(
    id: id,
    url: url,
    host: host,
    path: path,
    query: query,
    initiator: (initiator != null && initiator.isNotEmpty) ? initiator : this.initiator,
    method: (method != null && method.isNotEmpty) ? method : this.method,
    status: (status != null && status != 0) ? status : this.status,
    mimeType: (mimeType != null && mimeType.isNotEmpty) ? mimeType : this.mimeType,
    protocol: (protocol != null && protocol.isNotEmpty) ? protocol : this.protocol,
    startOffsetMs: startOffsetMs,
    durationMs: (durationMs != null && durationMs > 0) ? durationMs : this.durationMs,
    transferBytes: (transferBytes != null && transferBytes > 0) ? transferBytes : this.transferBytes,
    isPending: isPending ?? this.isPending,
    blockedReason: (blockedReason != null && blockedReason.isNotEmpty) ? blockedReason : this.blockedReason,
    requestHeaders: {...this.requestHeaders, ...?requestHeaders},
    responseHeaders: {...this.responseHeaders, ...?responseHeaders},
    requestBody: (requestBody != null && requestBody.isNotEmpty) ? requestBody : this.requestBody,
    responsePreview: (responsePreview != null && responsePreview.isNotEmpty) ? responsePreview : this.responsePreview,
  );

  /// Genera el comando `curl` reproducible real tal como Chrome DevTools ("Copy as cURL").
  String toCurlCommand() {
    String esc(String s) => s.replaceAll("'", r"'\''");
    final m = method.isEmpty ? 'GET' : method.toUpperCase();
    final parts = <String>["curl -X $m '${esc(url)}'"];
    for (final e in requestHeaders.entries) {
      parts.add("-H '${esc(e.key)}: ${esc(e.value)}'");
    }
    if (requestBody.isNotEmpty) {
      parts.add("--data-raw '${esc(requestBody)}'");
    }
    return parts.join(' \\\n  ');
  }
}
