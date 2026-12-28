// agy_bridge_openai.part.dart — Endpoint OpenAI-compatible y lectura JSON acotada del bridge CLI.
//
// QUÉ HACE:
// 1. Provee lectura segura de cuerpo HTTP acotada a 64 KB (`_readJsonObject`) con
//    manejo explícito de payload excedido (413) y JSON malformado (400).
// 2. Atiende `POST /v1/chat/completions` preservando mensajes `system`, historial
//    conversacional y `max_tokens` para clientes compatibles con OpenAI.
//
// CÓMO FUNCIONA:
// Se compila como `part` de `agy_bridge_server.dart` para compartir `_send`,
// `_respondJson` y `generateDirect` manteniendo ambos archivos por debajo de 200 líneas.
//
// POR QUÉ EXISTE:
// Evita lecturas sin límite de memoria (OOM/DoS) en `/v1/chat/completions` y
// elimina respuestas 500 ante JSON inválido.
part of 'agy_bridge_server.dart';

/// Error explícito lanzado cuando no hay motor LLM ni proveedor web disponible.
class AgyEngineUnavailableException implements Exception {
  const AgyEngineUnavailableException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Resultado estructurado de una acción real de cuenta (`login`, `switch`, `logout`).
class AgyAccountActionResult {
  const AgyAccountActionResult({
    required this.ok,
    required this.message,
    this.email,
  });

  final bool ok;
  final String message;
  final String? email;
}

extension AgyBridgeOpenAiHandlers on AgyBridgeServer {
  /// Enruta todas las peticiones HTTP del bridge previa validación Bearer.
  void _serve(HttpServer server) {
    server.listen((req) async {
      try {
        if (!_isAuthorized(req)) {
          await _respondJson(req.response, 401, {
            'status': 'UNAUTHORIZED',
            'error': 'Token Bearer de sesión ausente o inválido',
          });
          return;
        }
        final path = req.uri.path;
        if (req.method == 'POST' && path == '/agy') {
          await _handleAgy(req);
        } else if (req.method == 'POST' && path == '/v1/chat/completions') {
          await _handleOpenAiChat(req);
        } else if (req.method == 'GET' && path == '/agy/status') {
          await _handleStatus(req);
        } else if (req.method == 'GET' && path == '/agy/clis') {
          final clis = LocalCliRegistry.discoverAll()
              .map((c) => c.toJson())
              .toList(growable: false);
          await _respondJson(req.response, 200, {'clis': clis});
        } else if (req.method == 'GET' &&
            (path == '/agy/models' || path == '/v1/models')) {
          await _handleModels(req);
        } else if (req.method == 'GET' && path == '/agy/account') {
          await _handleAccount(req);
        } else if (req.method == 'POST' && path == '/agy/account/login') {
          await _handleAccountAction(req, 'login');
        } else if (req.method == 'POST' && path == '/agy/account/switch') {
          await _handleAccountAction(req, 'switch');
        } else if (req.method == 'POST' && path == '/agy/account/logout') {
          await _handleAccountAction(req, 'logout');
        } else {
          await _respondJson(req.response, 404, {'error': 'Ruta no encontrada'});
        }
      } catch (error) {
        await _respondJson(req.response, 500, {
          'status': 'ERROR',
          'error': 'Fallo interno del bridge: $error',
        });
      }
    }, onError: (_) {});
  }

  /// Lee y decodifica un objeto JSON acotado a [_maxRequestBytes] (64 KB).
  ///
  /// Responde automáticamente 413 si el cuerpo excede el límite o 400 si el
  /// JSON está malformado, devolviendo `null` cuando ya se envió la respuesta.
  Future<Map<String, dynamic>?> _readJsonObject(HttpRequest req) async {
    const maxBytes = AgyBridgeHandlers._maxRequestBytes;
    if (req.contentLength > maxBytes) {
      await _respondJson(req.response, 413, {'error': 'Payload excede 64 KB'});
      return null;
    }
    final chunks = <int>[];
    await for (final chunk in req) {
      chunks.addAll(chunk);
      if (chunks.length > maxBytes) {
        await _respondJson(req.response, 413, {'error': 'Payload excede 64 KB'});
        return null;
      }
    }
    final body = utf8.decode(chunks, allowMalformed: true);
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        await _respondJson(req.response, 400, {'error': 'JSON inválido'});
        return null;
      }
      return decoded;
    } on FormatException {
      await _respondJson(req.response, 400, {'error': 'JSON malformado'});
      return null;
    }
  }

  /// Atiende `POST /v1/chat/completions` preservando `system`, historial y `max_tokens`.
  ///
  /// Convierte la lista estándar OpenAI `messages` al contrato de `generateDirect`
  /// para que herramientas externas (Aider, Codex, clientes HTTP) no pierdan contexto.
  Future<void> _handleOpenAiChat(HttpRequest req) async {
    final decoded = await _readJsonObject(req);
    if (decoded == null) return;
    final rawMsgs = decoded['messages'];
    if (rawMsgs is! List || rawMsgs.isEmpty) {
      await _respondJson(req.response, 400, {'error': 'messages requerido'});
      return;
    }
    final systemParts = <String>[];
    final historyLines = <String>[];
    String lastUserPrompt = '';
    for (final item in rawMsgs) {
      if (item is! Map) continue;
      final role = '${item['role'] ?? ''}'.trim().toLowerCase();
      final content = '${item['content'] ?? ''}'.trim();
      if (content.isEmpty) continue;
      if (role == 'system') {
        systemParts.add(content);
      } else {
        historyLines.add('$role: $content');
        if (role == 'user') lastUserPrompt = content;
      }
    }
    final effectivePrompt = lastUserPrompt.isNotEmpty
        ? lastUserPrompt
        : (historyLines.isNotEmpty ? historyLines.last : '');
    if (effectivePrompt.isEmpty) {
      await _respondJson(req.response, 400, {'error': 'mensaje vacío'});
      return;
    }
    final priorTurns = historyLines.length > 1
        ? historyLines.sublist(0, historyLines.length - 1).join('\n')
        : '';
    final contextParts = <String>[
      if (systemParts.isNotEmpty) systemParts.join('\n'),
      if (priorTurns.isNotEmpty) 'Historial previo:\n$priorTurns',
    ];
    final maxTokens =
        (decoded['max_tokens'] as num?)?.toInt().clamp(64, 8192) ?? 512;
    try {
      final answer = await generateDirect(
        effectivePrompt,
        context: contextParts.isEmpty ? null : contextParts.join('\n\n'),
        maxTokens: maxTokens,
      );
      await _respondJson(req.response, 200, {
        'id': 'chatcmpl-nano',
        'object': 'chat.completion',
        'model': _activeModel,
        'choices': [
          {
            'index': 0,
            'message': {'role': 'assistant', 'content': answer},
            'finish_reason': 'stop',
          },
        ],
      });
    } on AgyEngineUnavailableException catch (e) {
      await _respondJson(req.response, 503, {
        'error': {'message': e.message, 'type': 'service_unavailable'},
      });
    }
  }
}
