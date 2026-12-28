// agy_bridge_account_handlers.part.dart — Handlers HTTP de estado, cuenta Google y modelos.
//
// QUÉ HACE:
// Atiende `/agy/status`, `/agy/account`, `/agy/account/*` (login/switch/logout)
// y `/agy/models` exponiendo el estado real del motor y la sesión Google observada.
//
// CÓMO FUNCIONA:
// Se compila como `part` de `agy_bridge_server.dart`, consulta `_prepareEngine()`
// y `_resolvedEmail()` sin simular cuentas ni planes no verificados.
//
// POR QUÉ EXISTE:
// Separa gestión de cuentas/estado del pipeline de inferencia y cumple < 200 líneas (SRP).
part of 'agy_bridge_server.dart';

extension AgyBridgeAccountHandlers on AgyBridgeServer {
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
}
