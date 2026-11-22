import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../execution/agent_tool_dispatcher.dart';
import 'nano_phone_mcp_tools.dart';

/// Servidor MCP JSON-RPC 2.0 sobre HTTP local para que agentes externos
/// (Claude Code, Codex, Cursor, Antigravity) controlen el teléfono Android
/// gobernado por [AgentToolDispatcher] y [PolicyEngine] (estilo Poki+).
final class NanoPhoneMcpServer {
  NanoPhoneMcpServer({
    required AgentToolDispatcher dispatcher,
    this.authToken,
  }) : _dispatcher = dispatcher;

  final AgentToolDispatcher _dispatcher;
  final String? authToken;
  HttpServer? _server;

  static const int _maxRequestBytes = 65536;

  bool get isRunning => _server != null;
  int? get port => _server?.port;

  /// Inicia el servidor MCP en [address]:[port] (por defecto loopback 127.0.0.1).
  Future<int> start({
    InternetAddress? address,
    int port = 8765,
  }) async {
    if (_server != null) return _server!.port;
    final server = await HttpServer.bind(
      address ?? InternetAddress.loopbackIPv4,
      port,
      shared: false,
    );
    _server = server;
    unawaited(_serveLoop(server));
    return server.port;
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  Future<void> _serveLoop(HttpServer server) async {
    await for (final req in server) {
      unawaited(_handleRequest(req));
    }
  }

  Future<void> _handleRequest(HttpRequest req) async {
    if (req.method == 'GET' && req.uri.path == '/health') {
      return _sendJson(req.response, 200, {
        'ok': true,
        'server': 'nano-phone-mcp',
        'tools': kNanoPhoneMcpToolSchemas.length,
      });
    }
    if (req.method != 'POST') {
      return _sendJson(req.response, 405, {'error': 'Method Not Allowed'});
    }
    if (!_isAuthorized(req)) {
      return _sendJson(req.response, 401, {'error': 'Unauthorized'});
    }

    try {
      if (req.contentLength > _maxRequestBytes) {
        return _sendJson(
          req.response,
          413,
          _rpcError(null, -32600, 'Payload exceeds 64 KB'),
        );
      }
      final chunks = <int>[];
      await for (final chunk in req) {
        chunks.addAll(chunk);
        if (chunks.length > _maxRequestBytes) {
          return _sendJson(
            req.response,
            413,
            _rpcError(null, -32600, 'Payload exceeds 64 KB'),
          );
        }
      }
      final raw = utf8.decode(chunks);
      final body = jsonDecode(raw);
      if (body is! Map<String, dynamic>) {
        return _sendJson(req.response, 400, _rpcError(null, -32600, 'Invalid Request'));
      }
      final id = body['id'];
      final method = body['method'] as String? ?? '';
      final params = body['params'] as Map<String, dynamic>? ?? const {};

      final result = await _dispatchRpc(method, params);
      if (id == null) {
        req.response.statusCode = 202;
        await req.response.close();
        return;
      }
      return _sendJson(req.response, 200, {
        'jsonrpc': '2.0',
        'id': id,
        'result': result,
      });
    } catch (e) {
      return _sendJson(req.response, 200, _rpcError(null, -32603, '$e'));
    }
  }

  Future<Map<String, dynamic>> _dispatchRpc(
    String method,
    Map<String, dynamic> params,
  ) async {
    switch (method) {
      case 'initialize':
        return {
          'protocolVersion': '2024-11-05',
          'capabilities': {'tools': {}},
          'serverInfo': {'name': 'nano-phone-mcp', 'version': '1.0.0'},
        };
      case 'notifications/initialized':
        return {};
      case 'tools/list':
        return {'tools': kNanoPhoneMcpToolSchemas};
      case 'tools/call':
        final name = (params['name'] as String? ?? '').trim();
        final args = params['arguments'] as Map<String, dynamic>? ?? const {};
        final call = ToolCall(
          tool: name,
          selector: args['selector']?.toString(),
          text: (args['text'] ?? args['url'])?.toString(),
          args: args,
        );
        final outcome = await _dispatcher.runToolGuarded(
          call,
          humanInitiated: false,
        );
        return {
          'content': [
            {'type': 'text', 'text': outcome.feedback},
          ],
          'isError': outcome.executionStatus == ToolExecutionStatus.failed,
        };
      default:
        throw StateError('Método MCP no soportado: $method');
    }
  }

  bool _isAuthorized(HttpRequest req) {
    final token = authToken;
    if (token == null || token.isEmpty) {
      return req.connectionInfo?.remoteAddress.isLoopback == true;
    }
    final header = req.headers.value(HttpHeaders.authorizationHeader) ?? '';
    final expected = 'Bearer $token';
    if (header.length != expected.length) return false;
    var diff = 0;
    for (var i = 0; i < expected.length; i++) {
      diff |= header.codeUnitAt(i) ^ expected.codeUnitAt(i);
    }
    return diff == 0;
  }

  static Map<String, dynamic> _rpcError(dynamic id, int code, String message) => {
    'jsonrpc': '2.0',
    'id': id,
    'error': {'code': code, 'message': message},
  };

  Future<void> _sendJson(
    HttpResponse res,
    int status,
    Map<String, dynamic> payload,
  ) async {
    res.statusCode = status;
    res.headers.contentType = ContentType.json;
    res.write(jsonEncode(payload));
    await res.close();
  }
}
