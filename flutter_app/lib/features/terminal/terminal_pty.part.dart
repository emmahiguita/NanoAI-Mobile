part of 'terminal_core.dart';

/// Componente pty: mantiene las operaciones existentes y el dueño de sesión.
mixin _TerminalPty on _TerminalStateBase {
  /// Aplica el tamaño del área visible al PTY y al buffer ANSI usando el estilo
  /// dinámico [_termStyle] (ajustable con dos dedos o botones A-/A+) y descontando
  /// el padding interno (8px) del ListView para evitar recortes en el borde derecho.
  @override
  void _applyPtySize(double w, double h) {
    if (_pty == null || !_ptyActive || _ansi == null) return;
    final m = AnsiMetrics.measure(_termStyle);
    final innerW = w - 8;
    final innerH = h - 8;
    if (innerW < m.cellW || innerH < m.cellH) return;
    // Alineado con _valid_pty_size en pty_jni.c (rows >= 2, cols >= 10) para
    // evitar que el modo horizontal con teclado abierto desincronice el PTY.
    final rows = (innerH / m.cellH).floor().clamp(2, 200);
    final cols = (innerW / m.cellW).floor().clamp(10, 300);
    if (rows == _ptyRows && cols == _ptyCols) return;
    _ptyRows = rows;
    _ptyCols = cols;
    final ansi = _ansi;
    final pty = _pty;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          pty == null ||
          pty.isClosed ||
          pty != _pty ||
          rows != _ptyRows ||
          cols != _ptyCols) {
        return;
      }
      ansi?.reset(rows: rows, cols: cols);
      pty.resize(rows, cols);
    });
  }

  /// Abre una sesión PTY y reinicia [_ptyRows]/[_ptyCols] a cero para que el
  /// primer frame ajuste inmediatamente las dimensiones reales de la pantalla.
  @override
  Future<void> _ptyOpen(
    List<String> argv, {
    Map<String, String>? env,
    String? ldPreload,
    void Function(String, Ln)? o,
  }) async {
    final out = o ?? _out;
    final pm = _ptyManager;
    if (pm == null) {
      out('[pty] gestor de sesiones no inicializado.', Ln.stderr);
      return;
    }
    final token = AgyBridgeServer.instance.sessionToken;
    final effectiveEnv = <String, String>{
      ...?env,
      if (token != null && token.isNotEmpty) 'NANO_AGY_TOKEN': token,
      if (token != null && token.isNotEmpty) 'OPENAI_API_KEY': token,
      if (token != null && token.isNotEmpty)
        'OPENAI_BASE_URL': 'http://127.0.0.1:7788/v1',
    };
    final ok = await pm.open(
      argv,
      env: effectiveEnv.isEmpty ? null : effectiveEnv,
      ldPreload:
          ldPreload ?? (_rootfs?.isInstalled == true ? 'libnanoroot.so' : null),
    );
    if (!ok) {
      out('[pty] no se pudo abrir la sesión interactiva.', Ln.stderr);
      return;
    }
    _pty = pm.session;
    _ansi = pm.ansi;
    _ptyRows = 0;
    _ptyCols = 0;
    if (!_ptyVisible) pm.pausePolling();
    syncContextualCliDrawer();
    widget.onPtyChanged?.call(true);
    if (mounted) setState(() {});
    out(
      '— terminal interactivo (Ctrl+C para SIGINT, escribe "exit") —',
      Ln.system,
    );
    out('pty> ', Ln.prompt);
  }

  /// Desconecta el buffer visible antes de liberar el proceso nativo.
  @override
  Future<void> _ptyClose({bool notify = true}) async {
    _pty = null;
    _ansi = null;
    final pm = _ptyManager;
    if (pm != null) {
      await pm.close();
    }
    syncContextualCliDrawer();
    widget.onPtyChanged?.call(false);
    if (notify && mounted) setState(() {});
  }
}
