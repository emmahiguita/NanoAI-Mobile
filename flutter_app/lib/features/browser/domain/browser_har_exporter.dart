// browser_har_exporter.dart — Serializador estándar HAR 1.2 estricto de tráfico real.
// QUÉ HACE: Convierte la lista viva de [BrowserInspectedResource] en un JSON HAR 1.2 válido
//   compatible con importación directa en Chrome DevTools, Firefox, Charles y Wireshark.
// CÓMO FUNCIONA: Mapea cabeceras como listas `{name, value}`, `startedDateTime` ISO-8601,
//   `queryString`, `postData`, `content` y `timings` conforme a la especificación W3C HAR 1.2.
// POR QUÉ EXISTE: Evita duplicar la lógica HAR entre la barra de Red y el puente Kali (< 199 líneas).
library;

import 'dart:convert';
import 'browser_service_snapshot.dart';

/// Exportador reutilizable al estándar oficial HTTP Archive (HAR 1.2).
class BrowserHarExporter {
  const BrowserHarExporter._();

  /// Serializa [items] reales a JSON HAR 1.2 importable por herramientas forenses y DevTools.
  static String encode(List<BrowserInspectedResource> items) {
    final baseTime = DateTime.now().toUtc();
    final har = {
      'log': {
        'version': '1.2',
        'creator': {'name': 'Nano Browser DevTools', 'version': '1.0'},
        'entries': [
          for (final r in items) _encodeEntry(r, baseTime),
        ],
      },
    };
    return const JsonEncoder.withIndent('  ').convert(har);
  }

  static Map<String, Object?> _encodeEntry(
    BrowserInspectedResource r,
    DateTime baseTime,
  ) {
    final started = baseTime
        .add(Duration(milliseconds: r.startOffsetMs))
        .toIso8601String();
    final httpVer = r.protocol.isEmpty ? 'HTTP/1.1' : r.protocol;
    final queryParams = _encodeQuery(r.url);
    return {
      'startedDateTime': started,
      'time': r.durationMs,
      '_startedOffsetMs': r.startOffsetMs,
      if (r.blockedReason.isNotEmpty) '_blockedReason': r.blockedReason,
      'request': {
        'method': r.method.isEmpty ? 'GET' : r.method,
        'url': r.url,
        'httpVersion': httpVer,
        'cookies': const <Object>[],
        'headers': _encodeHeaders(r.requestHeaders),
        'queryString': queryParams,
        'headersSize': -1,
        'bodySize': r.requestBody.isEmpty ? 0 : utf8.encode(r.requestBody).length,
        if (r.requestBody.isNotEmpty)
          'postData': {
            'mimeType': r.requestHeaders['content-type'] ??
                r.requestHeaders['Content-Type'] ??
                'text/plain',
            'text': r.requestBody,
          },
      },
      'response': {
        'status': r.status,
        'statusText': r.blockedReason.isNotEmpty ? r.blockedReason : '',
        'httpVersion': httpVer,
        'cookies': const <Object>[],
        'headers': _encodeHeaders(r.responseHeaders),
        'content': {
          'size': r.transferBytes,
          'mimeType': r.mimeType.isEmpty ? 'application/octet-stream' : r.mimeType,
          if (r.responsePreview.isNotEmpty) 'text': r.responsePreview,
        },
        'redirectURL': '',
        'headersSize': -1,
        'bodySize': r.transferBytes,
      },
      'cache': const <String, Object?>{},
      'timings': {'send': 0, 'wait': r.durationMs, 'receive': 0},
    };
  }

  static List<Map<String, String>> _encodeHeaders(Map<String, String> headers) => [
    for (final e in headers.entries) {'name': e.key, 'value': e.value},
  ];

  static List<Map<String, String>> _encodeQuery(String rawUrl) {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || uri.queryParametersAll.isEmpty) return const [];
    return [
      for (final e in uri.queryParametersAll.entries)
        for (final v in e.value) {'name': e.key, 'value': v},
    ];
  }
}
