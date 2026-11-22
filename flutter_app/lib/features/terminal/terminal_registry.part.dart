part of 'terminal_core.dart';

/// Componente registry: mantiene las operaciones existentes y el dueño de sesión.
mixin _TerminalRegistry on _TerminalStateBase {
  /// Registra los comandos de consola y el acceso directo a Antigravity CLI (`agy`)
  /// con soporte nativo en español para iniciar sesión, cerrar sesión y cambiar cuenta.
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
      if (const {'cerrar-sesion', 'logout', 'cambiar-cuenta'}.contains(sub)) {
        AgySessionHelper.logoutAndClearSession(_baseDir);
        AgyBridgeServer.instance.setAccountEmail(null);
        o(
          'Sesión CLI local limpiada.\n'
          'Para cambiar de correo en la app: Perfil → Cerrar sesión e inicia con otra cuenta.',
          Ln.info,
        );
        return;
      }
      if (sub == 'cuenta' || sub == 'login') {
        final email = AgySessionHelper.readActiveAccountEmail(_baseDir);
        o(
          email != null && email.isNotEmpty
              ? 'Cuenta de Google vinculada: $email\n'
                'Sesión CLI activa en ~/.gemini/antigravity-cli/antigravity-oauth-token\n'
                'Para cambiar de cuenta: agy logout y selecciona otra en Perfil.'
              : 'Sin cuenta de Google vinculada. Inicia sesión con Google en Perfil o en el navegador integrado.',
          Ln.info,
        );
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
    r('opencode', (a, c, o, _) async {
      await _ensureAgyBridgeReady();
      if (!Platform.isAndroid) {
        await _runDirectCli('opencode', a, o);
        return;
      }
      await _ptyOpen(['opencode', ...a], o: o);
    });
    r('codex', (a, c, o, _) async {
      await _ensureAgyBridgeReady();
      if (!Platform.isAndroid) {
        await _runDirectCli('codex', a, o);
        return;
      }
      await _ptyOpen(['codex', ...a], o: o);
    });
  }

  /// Ejecuta `agy`, `opencode` o `codex` directamente en Dart en iOS (sin PTY).
  Future<void> _runDirectCli(
    String cli,
    List<String> args,
    void Function(String, Ln) o,
  ) async {
    final srv = AgyBridgeServer.instance;
    final sub = args.isNotEmpty ? args.first.toLowerCase() : '';
    if (sub == 'status' || sub == '/status') {
      o('[$cli] Conectado a 127.0.0.1:${srv.port} · Modelo: ${srv.activeModel}', Ln.info);
      return;
    }
    if (sub == 'models' || sub == '/models') {
      o('nano-runtime-active\t${srv.activeModel}\thttp://127.0.0.1:${srv.port}/v1', Ln.stdout);
      return;
    }
    final cleaned = (sub == '-p' ? args.skip(1) : args).join(' ').trim();
    if (cleaned.isEmpty) {
      o('[$cli iOS] Bridge activo (127.0.0.1:${srv.port}/v1).\n'
        'Uso: $cli <prompt> | $cli status | $cli models | $cli cuenta', Ln.info);
      return;
    }
    final ans = await srv.generateDirect('[$cli] $cleaned');
    o(ans, Ln.stdout);
  }

  /// Asegura la configuración en español, los scripts CLI (`agy`, `opencode`, `codex`),
  /// la cuenta de Google sincronizada y el bridge HTTP 127.0.0.1:7788 antes de abrir PTY.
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
      engine: _engine,
      ensureEngineReady: widget.ensureEngineReady,
      modelLabel: widget.engineModelLabel,
      webAiFallback: gw == null
          ? null
          : (prompt) async {
              final req = WebAiTurnRouter.parseRequest(prompt);
              final res = await gw!.query(
                BrowserAiQuery(
                  providerId: req?.providerId ?? 'auto',
                  prompt: req?.prompt ?? prompt,
                ),
              );
              return res.isCompleted ? res.content.trim() : null;
            },
    );
    AgySessionHelper.writeBridgeTokenEnv(
      _baseDir,
      AgyBridgeServer.instance.sessionToken,
    );
    return ok;
  }
}
