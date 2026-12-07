// nano_qa_http_action.dart — Nodo HTTP/Webhook seguro estilo n8n para Estudio QA.
//
// QUÉ HACE:
// Ejecuta peticiones HTTP/HTTPS reales (`GET`, `POST`, `PUT`, `DELETE`) dentro de un flujo QA,
// almacenando el código de estado (`{{var}}_status`) y el cuerpo (`{{var}}`) en `runtimeVars`.
//
// CÓMO FUNCIONA:
// - `step.target`: `"METHOD https://url"` (por defecto `GET` si solo se indica la URL).
// - `step.value`: `"nombreVar"` o `"nombreVar|{jsonBody}"`.
// - Aplica timeout estricto (`step.timeoutMs`), límite de lectura de 64 KB para proteger RAM y
//   cierra siempre el `HttpClient` en `finally` para evitar sockets huérfanos.
//
// POR QUÉ EXISTE:
// Permite conectar flujos móviles con APIs REST y Webhooks externos (nivel n8n) sin dependencias extra.
library;

import 'dart:convert';
import 'dart:io';

import 'nano_qa_models.dart';

abstract final class NanoQaHttpAction {
  static const _maxBodyBytes = 64 * 1024;
  static const _allowedMethods = {'GET', 'POST', 'PUT', 'DELETE', 'PATCH'};

  /// Ejecuta la petición HTTP descrita en [step] y vuelca la respuesta en [runtimeVars].
  static Future<(bool, String)> execute(
    NanoQaStep step,
    Map<String, String> runtimeVars,
  ) async {
    final parsed = _parseTarget(step.target);
    if (parsed == null) {
      return (false, 'httpRequest requiere URL http(s) válida (ej. "GET https://...").');
    }
    final (method, uri) = parsed;
    final pipeIdx = step.value.indexOf('|');
    final varName = (pipeIdx >= 0 ? step.value.substring(0, pipeIdx) : step.value).trim();
    final reqBody = pipeIdx >= 0 ? step.value.substring(pipeIdx + 1).trim() : '';
    final timeout = Duration(milliseconds: step.timeoutMs.clamp(1000, 25000));

    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final req = await client.openUrl(method, uri).timeout(timeout);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json, text/plain, */*');
      if (reqBody.isNotEmpty) {
        req.headers.contentType = ContentType.json;
        req.write(reqBody);
      }
      final resp = await req.close().timeout(timeout);
      final bodyText = await _readBoundedBody(resp).timeout(timeout);
      final ok = resp.statusCode >= 200 && resp.statusCode < 300;
      if (varName.isNotEmpty) {
        runtimeVars[varName] = bodyText;
        runtimeVars['${varName}_status'] = resp.statusCode.toString();
      }
      final preview = bodyText.length > 90 ? '${bodyText.substring(0, 90)}…' : bodyText;
      return (ok, 'httpRequest($method ${uri.host}) -> ${resp.statusCode} [$preview]');
    } catch (e) {
      return (false, 'httpRequest($method ${uri.host}) falló: $e');
    } finally {
      client.close(force: true);
    }
  }

  static (String, Uri)? _parseTarget(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final parts = trimmed.split(RegExp(r'\s+'));
    final String method;
    final String urlText;
    if (parts.length >= 2 && _allowedMethods.contains(parts.first.toUpperCase())) {
      method = parts.first.toUpperCase();
      urlText = parts.sublist(1).join(' ');
    } else {
      method = 'GET';
      urlText = trimmed;
    }
    final uri = Uri.tryParse(urlText);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https') || uri.host.isEmpty) {
      return null;
    }
    return (method, uri);
  }

  static Future<String> _readBoundedBody(HttpClientResponse resp) async {
    final chunks = <int>[];
    await for (final chunk in resp) {
      final remaining = _maxBodyBytes - chunks.length;
      if (remaining <= 0) break;
      chunks.addAll(chunk.length <= remaining ? chunk : chunk.sublist(0, remaining));
    }
    return utf8.decode(chunks, allowMalformed: true).trim();
  }
}
