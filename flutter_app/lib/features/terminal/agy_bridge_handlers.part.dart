// agy_bridge_handlers.part.dart — Manejadores HTTP reales del bridge `agy`.
//
// QUÉ HACE: Atiende inferencia real (`/agy`), estado (`/agy/status`), catálogo
// real de modelos (`/agy/models`) y gestión de cuentas Google (`/agy/account*`).
// CÓMO FUNCIONA: Prioriza `@<proveedor>`, luego [_engine] (local/API Cloud) y, si
// no hay modelo cargado pero existe cuenta Google real, delega bajo demanda en
// tu sesión real de Gemini (`@gemini`). Si ninguno responde, devuelve HTTP 503.
// POR QUÉ: Cero simulaciones y aprovechamiento real de tu suscripción (< 200 líneas).
part of 'agy_bridge_server.dart';

extension AgyBridgeHandlers on AgyBridgeServer {
  static const String _unavailableMsg =
      'Motor Nano no disponible. Carga un modelo en Modelos, configura una API Cloud, '
      'inicia sesión con /login o usa @gemini / @chatgpt / @deepseek.';

  /// Ejecuta un prompt real en Dart (usado por iOS CLI y endpoints HTTP).
  Future<String> generateDirect(
    String prompt, {
    String? context,
    int maxTokens = 512,
  }) async {
    final clean = prompt.trim();
    if (clean.isEmpty) return '';
    final stripped = clean.replaceFirst(RegExp(r'^\[[^\]]+\]\s*'), '');
    if (stripped.startsWith('@')) {
      if (_webAiFallback == null) {
        throw const AgyEngineUnavailableException(
          'Pasarela Web AI no disponible en esta sesión.',
        );
      }
      final webAns = await _webAiFallback!(stripped);
      if (webAns != null && webAns.isNotEmpty) return webAns;
      throw const AgyEngineUnavailableException(
        'No se obtuvo respuesta del proveedor web. Verifica tu sesión en Navegador.',
      );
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
    // Si no hay modelo local/API activo pero hay cuenta Google real, usa Gemini Web.
    final email = _resolvedEmail();
    if (_webAiFallback != null && email != null && email.isNotEmpty) {
      final geminiAns = await _webAiFallback!('@gemini $stripped');
      if (geminiAns != null && geminiAns.isNotEmpty) return geminiAns;
    }
    throw const AgyEngineUnavailableException(_unavailableMsg);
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
      _accountEmail ?? AgySessionHelper.readActiveAccountEmail(_baseDir);

  Future<void> _handleStatus(HttpRequest req) async {
    final online = await _prepareEngine();
    final email = _resolvedEmail();
    final hasGoogle = email != null && email.isNotEmpty;
    final plan = _subscriptionPlan ?? 'Sin verificar (ejecuta /cuenta)';
    final modeLabel = online
        ? 'Motor neuronal activo ($_activeModel)'
        : hasGoogle && _webAiFallback != null
            ? 'Cuenta Google real (Gemini Web · $plan)'
            : 'Sin modelo local/API activo (usa Modelos o /login)';
    final detail =
        'Modelo: $_activeModel\nModo: $modeLabel\n'
        'Cuenta Google: ${email ?? 'Sin cuenta de correo activa'}\n'
        'Plan Gemini: $plan${_geminiModel != null ? ' ($_geminiModel)' : ''}\n'
        'Bridge local 127.0.0.1:${AgyBridgeServer._port} autenticado.';
    if (req.uri.queryParameters['format'] == 'text') {
      final hdr = (online || (hasGoogle && _webAiFallback != null))
          ? 'Estado: conectado'
          : 'Estado: sin motor activo';
      await _respondText(req.response, 200, '$hdr\n$detail');
      return;
    }
    await _respondJson(req.response, 200, {
      'status': online ? 'conectado' : (hasGoogle ? 'gemini_web' : 'sin_motor'),
      'model': _activeModel,
      'engineAttached': _engine != null,
      'neuralOnline': online,
      'online': online,
      'webAiAvailable': _webAiFallback != null,
      'accountEmail': email,
      'subscriptionPlan': _subscriptionPlan,
      'geminiModel': _geminiModel,
      'port': AgyBridgeServer._port,
    });
  }

  /// Expone la cuenta real y sonda bajo demanda el plan de suscripción en Gemini Web.
  Future<void> _handleAccount(HttpRequest req) async {
    final email = _resolvedEmail();
    final hasAccount = email != null && email.isNotEmpty;
    if (hasAccount && _subscriptionPlan == null && _probeSubscription != null) {
      await _probeSubscription!();
    }
    if (req.uri.queryParameters['format'] == 'text') {
      final planLine = _subscriptionPlan != null
          ? 'Suscripción Gemini observada: $_subscriptionPlan'
            '${_geminiModel != null ? ' · $_geminiModel' : ''}\n'
          : 'Suscripción Gemini: sin verificar (abre gemini.google.com en Navegador).\n';
      final text = hasAccount
          ? 'Cuenta de Google activa: $email\n$planLine'
            'Sesión CLI: ~/.gemini/antigravity-cli/antigravity-oauth-token\n'
            'Comandos: /cambiar-cuenta · /logout'
          : 'Sin cuenta de Google vinculada.\n'
            'Ejecuta /login (o "agy login") para iniciar sesión con tu cuenta real de Google.';
      await _respondText(req.response, 200, text);
      return;
    }
    await _respondJson(req.response, 200, {
      'authenticated': hasAccount,
      'email': email,
      'subscriptionPlan': _subscriptionPlan,
      'geminiModel': _geminiModel,
    });
  }

  /// Ejecuta `login`, `switch` o `logout` real y devuelve el resultado al PTY.
  Future<void> _handleAccountAction(HttpRequest req, String action) async {
    final wantsText = req.uri.queryParameters['format'] == 'text';
    final result = _accountAction != null
        ? await _accountAction!(action)
        : action == 'logout'
            ? () {
                AgySessionHelper.logoutAndClearSession(_baseDir);
                return const AgyAccountActionResult(
                  ok: true,
                  message: 'Sesión CLI de Google limpiada.',
                );
              }()
            : const AgyAccountActionResult(
                ok: false,
                message: 'Abre Terminal para completar el acceso con Google.',
              );
    final status = result.ok ? 200 : 400;
    if (wantsText) {
      await _respondText(req.response, status, result.message);
      return;
    }
    await _respondJson(req.response, status, {
      'ok': result.ok,
      'email': result.email,
      'message': result.message,
    });
  }

  Future<void> _handleModels(HttpRequest req) async {
    final online = await _prepareEngine();
    final endpoint = _engine?.baseUrl ?? 'http://127.0.0.1:7788';
    if (req.uri.queryParameters['format'] == 'text') {
      final state = online ? 'Activo' : 'Sin cargar';
      final geminiTag = _subscriptionPlan ?? 'Sesión Google Web';
      final lines = <String>[
        'nano-runtime-active\t$_activeModel ($state)\t$endpoint',
        if (_webAiFallback != null)
          'google-gemini-web\t$geminiTag${_geminiModel != null ? ' · $_geminiModel' : ''}\tgemini.google.com',
        if (_webAiFallback != null)
          'web-ai-accounts\t@gemini · @chatgpt · @deepseek · @claude\tNavegador Nano',
      ];
      await _respondText(req.response, 200, lines.join('\n'));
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
      ],
    });
  }

  static const int _maxRequestBytes = 65536;

  /// Procesa `POST /agy` con cuerpo acotado (64 KB) y error 503 explícito sin motor.
  Future<void> _handleAgy(HttpRequest req) async {
    final decoded = await _readJsonObject(req);
    if (decoded == null) return;
    final prompt = (decoded['prompt'] as String? ?? '').trim();
    final context = (decoded['context'] as String?)?.trim();
    final maxTokens =
        (decoded['maxTokens'] as num?)?.toInt().clamp(64, 8192) ?? 512;
    final wantsText = decoded['format'] == 'text';
    if (prompt.isEmpty) {
      await _respondJson(req.response, 400, {'error': 'prompt requerido'});
      return;
    }
    try {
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
          'subscriptionPlan': _subscriptionPlan,
        });
      }
    } on AgyEngineUnavailableException catch (e) {
      if (wantsText) {
        await _respondText(req.response, 503, e.message);
      } else {
        await _respondJson(req.response, 503, {
          'status': 'ERROR',
          'error': e.message,
        });
      }
    }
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
