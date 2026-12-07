part of 'terminal_core.dart';

/// Componente registry: registra plugins, comandos de terminal y el acceso real
/// a Antigravity CLI (`agy`) con login, cambio y cierre de cuenta Google.
mixin _TerminalRegistry on _TerminalStateBase {
  @override
  void _buildRegistry() {
    void r(String n, CmdFn fn) => _cmds[n] = fn;
    final s = _services;
    SystemPlugin().register(r, s);
    DevOpsPlugin().register(r, s);
    DashboardPlugin().register(r, s);
    MonitorPlugin().register(r, s);
    NetworkPlugin().register(r, s);
    PkgPlugin().register(r, s);
    ProcessPlugin().register(r, s);
    BotPlugin().register(r, s);

    _registerDiagnostics();
    _registerGpu();
    _registerInference();
    _registerTuning();

    r('pty', (a, c, o, _) async {
      if (a.isNotEmpty && (a[0] == 'close' || a[0] == 'exit')) {
        _ptyClose();
        o('PTY cerrado.', Ln.info);
        return;
      }
      await _ensureAgyBridgeReady();
      final target = a.isEmpty ? ['bash'] : a;
      await _ptyOpen(target, o: o);
    });
    r('agy', (a, c, o, _) async {
      final bridgeReady = await _ensureAgyBridgeReady();
      if (!bridgeReady) {
        o('Antigravity: no se pudo iniciar el bridge local.', Ln.stderr);
        return;
      }
      final sub = a.isNotEmpty ? a.first.toLowerCase() : '';
      if (const {'cerrar-sesion', 'logout'}.contains(sub)) {
        final res = await _runAgyAccountAction('logout');
        o(res.message, res.ok ? Ln.info : Ln.stderr);
        return;
      }
      if (const {'cambiar-cuenta', 'switch'}.contains(sub)) {
        o('Abriendo selector de cuentas de Google…', Ln.info);
        final res = await _runAgyAccountAction('switch');
        o(res.message, res.ok ? Ln.success : Ln.warn);
        return;
      }
      if (sub == 'login') {
        o('Iniciando sesión real con Google…', Ln.info);
        final res = await _runAgyAccountAction('login');
        o(res.message, res.ok ? Ln.success : Ln.warn);
        return;
      }
      if (sub == 'cuenta') {
        final email = AgySessionHelper.readActiveAccountEmail(_baseDir);
        if (email != null && email.isNotEmpty) {
          await _probeGeminiSubscription();
          final plan = AgyBridgeServer.instance.subscriptionPlan;
          final model = AgyBridgeServer.instance.geminiModel;
          final planLine = plan != null
              ? 'Suscripción Gemini observada: $plan${model != null ? ' · $model' : ''}\n'
              : 'Suscripción Gemini: sin verificar (abre gemini.google.com en Navegador).\n';
          o(
            'Cuenta de Google vinculada: $email\n$planLine'
            'Sesión CLI activa en ~/.gemini/antigravity-cli/antigravity-oauth-token\n'
            'Comandos: agy cambiar-cuenta | agy logout',
            Ln.info,
          );
        } else {
          o(
            'Sin cuenta de Google vinculada.\n'
            'Ejecuta "agy login" para iniciar sesión con tu cuenta real de Google.',
            Ln.info,
          );
        }
        return;
      }
      if (!Platform.isAndroid) {
        await _runDirectCli('agy', a, o);
        return;
      }
      await _ptyOpen(['agy', ...a], o: o);
    });
    r('antigravity', (a, c, o, af) => _cmds['agy']!(a, c, o, af));
    r('cuenta', (a, c, o, af) => _cmds['agy']!(['cuenta', ...a], c, o, af));
    (this as NanoTerminalState)._registerCompanionClis(r);
  }

  Future<AgyAccountActionResult> _runAgyAccountAction(String action) =>
      AgyAccountActions.execute(
        context: mounted ? context : null,
        baseDir: _baseDir,
        action: action,
      );

  /// Ejecuta `agy`, `opencode` o `codex` directamente en Dart en iOS (sin PTY).
  Future<void> _runDirectCli(
    String cli,
    List<String> args,
    void Function(String, Ln) o,
  ) async {
    final srv = AgyBridgeServer.instance;
    final sub = args.isNotEmpty ? args.first.toLowerCase() : '';
    if (sub == 'status' || sub == '/status') {
      final email = srv.accountEmail ?? 'Sin cuenta';
      o(
        '[$cli] Bridge 127.0.0.1:${srv.port} · Modelo: ${srv.activeModel} · Google: $email',
        Ln.info,
      );
      return;
    }
    if (sub == 'models' || sub == '/models') {
      o('nano-runtime-active\t${srv.activeModel}\thttp://127.0.0.1:${srv.port}/v1', Ln.stdout);
      return;
    }
    final cleaned = (sub == '-p' ? args.skip(1) : args).join(' ').trim();
    if (cleaned.isEmpty) {
      o(
        '[$cli iOS] Bridge activo (127.0.0.1:${srv.port}/v1).\n'
        'Uso: $cli <prompt> | $cli @gemini <prompt> | $cli login | $cli cambiar-cuenta | $cli status',
        Ln.info,
      );
      return;
    }
    try {
      final ans = await srv.generateDirect('[$cli] $cleaned');
      o(ans, Ln.stdout);
    } on AgyEngineUnavailableException catch (e) {
      o(e.message, Ln.stderr);
    }
  }

  Future<({String? plan, String? model})> _probeGeminiSubscription({
    bool onlyIfSessionOpen = false,
  }) async {
    if (!mounted) return (plan: null, model: null);
    final container = ProviderScope.containerOf(context, listen: false);
    return AgyGeminiSubscriptionProbe.probe(
      sessionManager: container.read(browserAiSessionManagerProvider),
      registry: container.read(browserAiProviderRegistryProvider),
      onlyIfSessionOpen: onlyIfSessionOpen,
    );
  }

  /// Asegura la configuración en español, scripts CLI, cuenta Google y bridge HTTP 127.0.0.1:7788.
  @override
  Future<bool> _ensureAgyBridgeReady() async {
    BrowserAiGateway? gw;
    if (mounted) {
      final container = ProviderScope.containerOf(context, listen: false);
      container.read(nanoPhoneMcpControllerProvider);
      gw = container.read(browserAiGatewayProvider);
    }
    AgySessionHelper.ensureSpanishConfig(_baseDir);
    AgySessionHelper.readActiveAccountEmail(_baseDir);
    final ok = await AgyBridgeServer.instance.start(
      owner: this,
      engine: _engine,
      ensureEngineReady: widget.ensureEngineReady,
      baseDir: _baseDir,
      modelLabel: widget.engineModelLabel,
      accountAction: _runAgyAccountAction,
      probeSubscription: _probeGeminiSubscription,
      webAiFallback: gw == null
          ? null
          : (prompt) async {
              final req = WebAiTurnRouter.parseRequest(prompt);
              if (req == null) return null;
              final res = await gw!.query(
                BrowserAiQuery(
                  providerId: req.providerId,
                  prompt: req.prompt,
                  openLoginOnAuthRequired: false,
                ),
              );
              if (res.isCompleted) {
                if (req.providerId == 'gemini') {
                  unawaited(_probeGeminiSubscription(onlyIfSessionOpen: true));
                }
                return res.content.trim();
              }
              if (res.needsUserAction) {
                return '[${req.providerId}] ${res.error} '
                    'Abre la pestaña Navegador para iniciar sesión.';
              }
              return null;
            },
    );
    AgySessionHelper.writeBridgeTokenEnv(
      _baseDir,
      AgyBridgeServer.instance.sessionToken,
    );
    return ok;
  }
}
