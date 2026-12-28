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
