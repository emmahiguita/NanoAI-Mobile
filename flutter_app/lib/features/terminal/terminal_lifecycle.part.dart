part of 'terminal_core.dart';

/// Componente lifecycle: mantiene las operaciones existentes y el dueño de sesión.
mixin _TerminalLifecycle on _TerminalStateBase {
  /// Añade salida solo durante la vida de la sesión y agrupa el desplazamiento.
  @override
  void _out(String t, Ln ty) {
    if (t.isEmpty && ty == Ln.stdout) return;
    if (!_alive || !mounted) return;
    _controller.out(t, ty);
    if (!_scrollPending) {
      _scrollPending = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollPending = false;
        if (_alive && _sc.hasClients) _sc.jumpTo(_sc.position.maxScrollExtent);
      });
    }
  }

  @override
  void _after(Duration d, VoidCallback cb) {
    late final Timer t;
    t = Timer(d, () {
      _timers.remove(t); // no acumular timers muertos en sesiones largas
      if (_alive) cb();
    });
    _timers.add(t);
  }

  /// Inicializa recursos por pestaña cuando la consola se monta por primera vez.
  @override
  void initState() {
    super.initState();
    final state = WidgetsBinding.instance.lifecycleState;
    _lifecycleAllowsPty = state == null || state == AppLifecycleState.resumed;
    _engine = widget.engine ?? LLMEngineClient();
    _ctx.cwd = widget.initialCwd;
    _realFs = RealFsShell(
      root: Platform.isAndroid
          ? '/data/data/dev.nanoai.mobile/files/nano'
          : '${Directory.systemTemp.path}/nano_real_root',
    );
    _buildRegistry(); // terminal-specific commands (ai, gpu, docker, kali, etc.)
    _fetchDeviceIdentity(); // async: uid, uname, hostname reales del device
    _initShell(); // async: extrae bash/toybox + verifica rootfs (crea ShellExecutor + RootfsManager compartidos)
    _noar.load(); // async: carga librería de comandos guardados
    final platformTitle = Platform.isIOS
        ? 'NanoTerminal  iOS Sandbox Shell'
        : Platform.isWindows
            ? 'NanoTerminal  Windows Shell'
            : Platform.isAndroid
                ? 'NanoTerminal  rootfs ARM64'
                : 'NanoTerminal  Host POSIX Shell';
    final platformMode = Platform.isIOS
        ? 'Modo: Dart-POSIX Shell (fs real + pipes + HTTP)'
        : Platform.isWindows
            ? 'Modo: PowerShell / CMD nativo (ejecución real en PC)'
            : Platform.isAndroid
                ? 'Modo: auto-PTY (bash interactivo real)'
                : 'Modo: Shell nativa del sistema (ejecución real)';
    _out(platformTitle, Ln.header);
    _out(platformMode, Ln.info);
    _out('', Ln.stdout);
    _loadHistory();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  /// La ruta y el primer plano son condiciones acumulativas para leer el PTY.
  @override
  void handleLifecycleState(AppLifecycleState state) {
    _lifecycleAllowsPty = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.detached) {
      _ptyManager?.dispose();
      return;
    }
    _syncPtyVisibility();
  }

  /// Seleccionar una pestaña vuelve a evaluar su visibilidad efectiva.
  @override
  void didUpdateWidget(covariant NanoTerminal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible != oldWidget.visible) _syncPtyVisibility();
    if (widget.engineModelLabel != oldWidget.engineModelLabel) {
      AgyBridgeServer.instance.updateModelLabel(widget.engineModelLabel);
    }
  }

  /// Pausa lecturas sin cerrar el proceso interactivo de la pestaña.
  void _syncPtyVisibility() {
    if (_ptyVisible) {
      _ptyManager?.resumePolling();
      _autoOpenBash();
    } else {
      _ptyManager?.pausePolling();
    }
    syncContextualCliDrawer();
  }

  /// Abre bash solo con un gestor listo y una pestaña visible.
  /// Si la apertura falla, la sesión podrá intentarlo al volver al primer plano.
  @override
  void _autoOpenBash() {
    if (!Platform.isAndroid ||
        !_ptyVisible ||
        _ptyManager == null ||
        _autoPtyDone ||
        _ptyActive ||
        widget.initialCommand?.trim().isNotEmpty == true) {
      return;
    }
    _autoPtyDone = true;
    unawaited(_openAutomaticBash());
  }

  /// Sincroniza el directorio real del prompt y prepara el bridge/CLI antes de abrir bash.
  Future<void> _openAutomaticBash() async {
    try {
      await _ensureAgyBridgeReady();
      if (!_alive || !mounted) return;
      await _ptyOpen(
        ['bash'],
        env: {'PROMPT_COMMAND': r'printf "\033]7;file://%s\033\\" "$PWD"'},
      );
    } finally {
      if (!_ptyActive) _autoPtyDone = false;
    }
  }

  /// Libera recursos propios al cerrar la pestaña. El entorno Linux es compartido.
  @override
  void dispose() {
    AgyBridgeServer.instance.detachOwner(this);
    NanoContextualDrawerRegistry.instance.unregister(this);
    _saveHistory();
    _alive = false;

    _ptyClose(notify: false);
    _ptyManager?.dispose();
    _ptyManager = null;
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    _cron?.dispose();
    _cron = null;
    // TER-AUT-03: mata daemons activos (share_http / sshd_daemon) si el tab
    // se cierra sin `stop` explícito. El ShellExecutor pertenece a
    // TerminalDependencies (singleton); solo matamos los tags de ESTA sesión.
    _dispatcher?.dispose();
    _realFs.killActiveProcess();
    // El shell y el runtime Docker pertenecen a TerminalDependencies
    // (singleton compartido entre pestañas). Cerrar UNA pestaña no debe
    // matar los workers FFI ni el runtime de las demás sesiones: el dueño
    // único los libera en TerminalDependencies.dispose() (vida de la app).
    if (widget.engine == null) _engine?.dispose();
    _controller.dispose();
    _localIn?.dispose();
    _sc.dispose();
    _localFn?.dispose();
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }
}
