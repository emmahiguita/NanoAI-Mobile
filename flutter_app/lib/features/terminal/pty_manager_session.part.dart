part of 'pty_manager.dart';

/// Extension de sesion y ciclo de vida de [PtyManager].
///
/// Encapsula el enlace de eventos ANSI, sincronizacion con el master fd nativo,
/// senales de proceso, redimensionado dinámico y liberacion diferida.
extension _PtyManagerSession on PtyManager {
  /// Conecta el buffer ANSI y los streams de salida/cierre con el proceso PTY.
  void _wireAnsiTerminal(PtySession ses, List<String> resolvedArgv) {
    _session = ses;
    _activeArgv = List<String>.unmodifiable(resolvedArgv);

    final oldAnsi = _ansi;
    final ansi = AnsiTerminal(rows: 24, cols: 80);
    _ansi = ansi;
    ansi.onResponse = (data) => _session?.write(data);
    ansi.onClipboard = (text) {
      try {
        Clipboard.setData(ClipboardData(text: text));
      } catch (_) {}
    };
    ansi.onCwd = onCwd;
    ansi.onFocusChange = ({required bool focused}) {
      _session?.write(focused ? '\x1b[I' : '\x1b[O');
    };

    if (oldAnsi != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          oldAnsi.dispose();
        } catch (_) {}
      });
    }

    var lastTitle = '';
    // Captura la instancia local para evitar dereferenciar `_ansi` nulo tras cierre.
    ansi.addListener(() {
      if (_disposed || !identical(_ansi, ansi)) return;
      final t = ansi.title;
      if (t.isNotEmpty && t != lastTitle) {
        lastTitle = t;
        onTitle?.call(t);
      }
    });

    _outputSub = ses.output.listen((data) {
      _ansi?.feedBytes(data);
    });

    _doneSub = ses.done.listen((_) {
      if (_disposed || _session != ses) return;
      _session = null;
      _activeArgv = null;
      _notifyEndAndDisposeAnsi();
    });
  }

  /// Limpia el estado interno tras el fin/cierre de la sesion.
  void _notifyEndAndDisposeAnsi() {
    final term = _ansi;
    _ansi = null;
    logger?.event('pty.manager.session.end', layer: 'pty-manager');
    onSessionEnd?.call();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      term?.dispose();
    });
  }

  /// Cierra de forma asincrona la sesion activa cancelando suscripciones.
  Future<void> _closeActiveSession(PtySession s) async {
    logger?.event(
      'pty.manager.close.start',
      layer: 'pty-manager',
      data: {'sessionId': s.id},
    );
    _session = null;
    _activeArgv = null;
    try {
      _outputSub?.cancel();
      _outputSub = null;
      _doneSub?.cancel();
      _doneSub = null;
      await s.close();
    } catch (e, st) {
      logger?.event(
        'pty.manager.close.error',
        layer: 'pty-manager',
        error: e,
        stackTrace: st,
        data: {'sessionId': s.id},
      );
    }
    _notifyEndAndDisposeAnsi();
  }

  /// Redimensiona las filas y columnas del terminal ANSI y envia SIGWINCH al PTY.
  void _resize(int w, int h, {double? cellW, double? cellH}) {
    if (!isActive) return;
    final cols = cellW != null ? (w / cellW).floor().clamp(20, 300) : 80;
    final rows = cellH != null ? (h / cellH).floor().clamp(5, 100) : 24;
    _ansi?.reset(rows: rows, cols: cols);
    _session?.resize(rows, cols);
  }

  /// Gestiona transiciones de ciclo de vida de la aplicacion en segundo plano.
  void _handleLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        pausePolling();
        break;
      case AppLifecycleState.resumed:
        resumePolling();
        break;
      case AppLifecycleState.detached:
        dispose();
        break;
    }
  }

  /// Libera recursos y cierra la sesion PTY activa definitivamente.
  void _disposeInternal() {
    if (_disposed) return;
    _disposed = true;
    _session?.pausePolling();
    _outputSub?.cancel();
    _outputSub = null;
    _doneSub?.cancel();
    _doneSub = null;
    final s = _session;
    _session = null;
    _activeArgv = null;
    _notifyEndAndDisposeAnsi();
    if (s != null) {
      unawaited(s.close().catchError((_) {}));
    }
  }
}
