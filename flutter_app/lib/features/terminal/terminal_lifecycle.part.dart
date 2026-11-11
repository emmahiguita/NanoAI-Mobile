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
    _out('NanoTerminal  rootfs ARM64', Ln.header);
    _out('Modo: auto-PTY (bash interactivo real)', Ln.info);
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
  }

  /// Pausa lecturas sin cerrar el proceso interactivo de la pestaña.
  void _syncPtyVisibility() {
    if (_ptyVisible) {
      _ptyManager?.resumePolling();
      _autoOpenBash();
    } else {
      _ptyManager?.pausePolling();
    }
  }

  /// Abre bash una vez. El retraso no puede iniciar un proceso si durante
  /// la espera se ocultó la consola. Podrá intentarlo al volver.
  @override
  void _autoOpenBash() {
    if (!_ptyVisible ||
        _ptyManager == null ||
        _autoPtyDone ||
        _ptyActive ||
        widget.initialCommand != null) {
      return;
    }
    _autoPtyDone = true;
    _after(const Duration(milliseconds: 500), () {
      if (!_ptyVisible) {
        _autoPtyDone = false;
        return;
      }
      if (_ptyActive) return;
      _ptyOpen(
        ['bash'],
        env: {'PROMPT_COMMAND': r'printf "\033]7;file://%s\033\\" "$PWD"'},
      );
    });
  }

  /// Libera recursos propios al cerrar la pestaña. El entorno Linux es compartido.
  @override
  void dispose() {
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
