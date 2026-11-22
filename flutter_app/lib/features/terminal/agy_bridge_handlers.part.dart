part of 'agy_bridge_server.dart';

/// Manejadores HTTP del bridge `agy` (/agy, /v1/chat/completions, /agy/status, /agy/models)
/// y ejecución directa multiplataforma (Android + iOS) (< 200 líneas).
extension AgyBridgeHandlers on AgyBridgeServer {
  /// Ejecuta un prompt directamente en Dart (usado por iOS CLI y endpoints HTTP).
  Future<String> generateDirect(
    String prompt, {
    String? context,
    int maxTokens = 512,
  }) async {
    final clean = prompt.trim();
    if (clean.isEmpty) return '';
    final stripped = clean.replaceFirst(RegExp(r'^\[[^\]]+\]\s*'), '');
    if (stripped.startsWith('@') && _webAiFallback != null) {
      final webAns = await _webAiFallback!(stripped);
      if (webAns != null && webAns.isNotEmpty) return webAns;
    }
    if (await _prepareEngine()) {
      try {
        final result = await _engine!.generate(
          prompt: clean,
          context: (context != null && context.isNotEmpty) ? context : null,
          maxTokens: maxTokens,
          requestTimeout: const Duration(seconds: 90),
        );
        final text = result.text.trim();
        if (text.isNotEmpty) return text;
      } catch (_) {}
    }
    if (_webAiFallback != null) {
      final webAns = await _webAiFallback!(stripped);
      if (webAns != null && webAns.isNotEmpty) return webAns;
    }
    return const AgyAgentLogic().analyze(prompt: clean, model: _activeModel);
  }
  Future<bool> _prepareEngine() async {
    final engine = _engine;
    if (engine == null) return false;
    final ensureReady = _ensureEngineReady;
    if (ensureReady != null) {
      try {
        final ready = await ensureReady().timeout(const Duration(seconds: 90));
        if (!ready) return false;
      } catch (_) {
        return false;
      }
    }
    try {
      return await engine.isOnline(
        attempts: 1,
        requestTimeout: const Duration(seconds: 4),
      );
    } catch (_) {
      return false;
    }
  }

  String? _resolvedEmail() =>
      _accountEmail ?? AgySessionHelper.readActiveAccountEmail('');

  Future<void> _handleStatus(HttpRequest req) async {
    final online = await _prepareEngine();
    final email = _resolvedEmail();
    final account = email ?? 'Sin cuenta de correo activa';
    final modeLabel = online
        ? 'Motor neuronal activo ($_activeModel)'
        : 'Asistente Agéntico Nano (AgyAgentLogic · sin modelo en RAM)';
    final detail =
        'Modelo: $_activeModel\nModo: $modeLabel\nCuenta Google: $account\n'
        'Bridge local 127.0.0.1:${AgyBridgeServer._port} operativo.';
    if (req.uri.queryParameters['format'] == 'text') {
      await _respondText(req.response, 200, 'Estado: conectado\n$detail');
      return;
    }
    await _respondJson(req.response, 200, {
      'status': 'conectado',
      'model': _activeModel,
      'engineAttached': _engine != null,
      'neuralOnline': online,
      'online': true,
      'accountEmail': email,
      'port': AgyBridgeServer._port,
    });
  }

  /// Expone el estado de la cuenta sincronizada entre la app y el CLI.
  Future<void> _handleAccount(HttpRequest req) async {
    final email = _resolvedEmail();
    final hasAccount = email != null && email.isNotEmpty;
    if (req.uri.queryParameters['format'] == 'text') {
      final text = hasAccount
          ? 'Cuenta de Google activa: $email\n'
            'Sesión OAuth CLI: ~/.gemini/antigravity-cli/antigravity-oauth-token\n'
            'Para cambiar de cuenta: ejecuta "agy logout" o ve a Perfil → Elegir otra cuenta de Google.'
          : 'Sin cuenta de Google vinculada.\n'
            'Inicia sesión con Google en Perfil o en el navegador integrado de Nano.';
      await _respondText(req.response, 200, text);
      return;
    }
    await _respondJson(req.response, 200, {
      'authenticated': hasAccount,
      'email': email,
    });
  }

  Future<void> _handleModels(HttpRequest req) async {
    final online = await _prepareEngine();
    final endpoint = _engine?.baseUrl ?? 'http://127.0.0.1:7788';
    if (req.uri.queryParameters['format'] == 'text') {
      final text = online
          ? 'nano-runtime-active\t$_activeModel (En RAM)\t$endpoint\n'
            'agy-agent-logic\tAsistente Agéntico Nano (Fallback local)\t127.0.0.1:7788'
          : 'agy-agent-logic\tAsistente Agéntico Nano ($_activeModel)\t127.0.0.1:7788';
      await _respondText(req.response, 200, text);
      return;
    }
    await _respondJson(req.response, 200, {
      'models': [
        {
          'id': 'nano-runtime-active',
          'label': _activeModel,
          'endpoint': endpoint,
          'online': online,
        },
        {
          'id': 'agy-agent-logic',
          'label': 'Asistente Agéntico Nano',
          'endpoint': 'http://127.0.0.1:7788',
          'online': true,
        },
      ],
    });
  }

  static const int _maxRequestBytes = 65536;

  Future<void> _handleAgy(HttpRequest req) async {
    if (req.contentLength > _maxRequestBytes) {
      await _respondJson(req.response, 413, {'error': 'Payload excede 64 KB'});
      return;
    }
    final chunks = <int>[];
    await for (final chunk in req) {
      chunks.addAll(chunk);
      if (chunks.length > _maxRequestBytes) {
        await _respondJson(req.response, 413, {'error': 'Payload excede 64 KB'});
        return;
      }
    }
    final body = utf8.decode(chunks, allowMalformed: true);
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      await _respondJson(req.response, 400, {'error': 'JSON inválido'});
      return;
    }
    final prompt = (decoded['prompt'] as String? ?? '').trim();
    final context = (decoded['context'] as String?)?.trim();
    final maxTokens =
        (decoded['maxTokens'] as num?)?.toInt().clamp(64, 4096) ?? 512;
    final wantsText = decoded['format'] == 'text';
    if (prompt.isEmpty) {
      await _respondJson(req.response, 400, {'error': 'prompt requerido'});
      return;
    }

    final answer = await generateDirect(
      prompt,
      context: context,
      maxTokens: maxTokens,
    );
    if (wantsText) {
      await _respondText(req.response, 200, answer);
    } else {
      await _respondJson(req.response, 200, {
        'status': 'SUCCESS',
        'result': answer,
        'model': _activeModel,
        'accountEmail': _resolvedEmail(),
      });
    }
  }

  Future<void> _handleOpenAiChat(HttpRequest req) async {
    final body = await utf8.decoder.bind(req).join();
    final decoded = jsonDecode(body);
    final msgs = (decoded is Map ? decoded['messages'] : null);
    final last = (msgs is List && msgs.isNotEmpty && msgs.last is Map)
        ? '${(msgs.last as Map)['content'] ?? ''}'
        : '';
    final answer = await generateDirect(last);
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
  }

  Future<void> _respondJson(HttpResponse response, int status, Object body) =>
      _send(response, status, ContentType.json, jsonEncode(body));

  Future<void> _respondText(HttpResponse response, int status, String body) =>
      _send(response, status, ContentType.text, body);

  Future<void> _send(
    HttpResponse response,
    int status,
    ContentType type,
    String body,
  ) async {
    final bytes = utf8.encode(body);
    response.statusCode = status;
    response.headers.contentType = type;
    response.contentLength = bytes.length;
    response.persistentConnection = false;
    response.add(bytes);
    await response.close();
  }
}
