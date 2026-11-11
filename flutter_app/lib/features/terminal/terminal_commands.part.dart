part of 'terminal_core.dart';

/// Componente commands: mantiene las operaciones existentes y el dueño de sesión.
mixin _TerminalCommands on _TerminalStateBase {
  void _exec(String raw) {
    CommandExecutor.execute(raw, _execCtx());
  }

  /// TER-10 — "usar" un comando de la Noar Library en el terminal activo.
  @override
  void _useCommand(String cmd) {
    if (_ptyActive) {
      _pty!.writeBytes(utf8.encode(cmd));
      _pty!.writeBytes([0x0d]);
      _fn.requestFocus();
    } else {
      _in.text = cmd;
      _exec(cmd);
    }
  }

  /// Expone la ejecución de comandos para la Barra Universal y el Panel de
  /// Antigravity en español, interceptando acciones de cuenta (`cerrar-sesion`,
  /// `cambiar-cuenta`) incluso cuando un PTY interactivo está abierto.
  @override
  Future<void> executeCommand(String cmd) async {
    if (!_alive || !mounted) return;
    final trimmed = cmd.trim();
    if (trimmed == 'agy cerrar-sesion' ||
        trimmed == 'agy logout' ||
        trimmed == 'agy cambiar-cuenta' ||
        trimmed == 'agy login') {
      if (_ptyActive) {
        _pty?.writeBytes('/logout\r'.codeUnits);
        await _ptyClose();
      }
      await CommandExecutor.execute(trimmed, _execCtx());
      return;
    }
    if (trimmed == 'agy' || trimmed == 'antigravity') {
      AgySessionHelper.ensureSpanishConfig(_baseDir);
      if (_ptyActive) {
        _pty!.writeBytes('agy 2>/dev/null\r'.codeUnits);
        return;
      }
    }
    await CommandExecutor.execute(cmd, _execCtx());
  }

  /// Construye el contexto de ejecución del CommandExecutor (T0.1B).
  @override
  CmdExecCtx _execCtx() {
    if (_hist.length > 1000) {
      _hist.removeRange(0, _hist.length - 1000);
    }
    return CmdExecCtx(
      out: _out,
      after: _after,
      pty: _pty,
      ptyActive: _ptyActive,
      closePty: () => _ptyClose(),
      openPty: (argv) => _ptyOpen(argv),
      ps1: _ps1,
      history: _hist,
      historyIndex: _hIdx,
      input: _in,
      saveToNoar: (cmd, tag) => _noar.save(cmd, tag),
      tagFor: (cmd) => CommandTagger.tag(cmd),
      dispatcher: _dispatcher,
      hasShellOps: _hasShellOps,
      shell: _shell,
      bashCwd: _bashCwd,
      rootfs: _rootfs,
      realFs: _realFs,
      isAndroid: Platform.isAndroid,
      rootfsEnv: _deps.rootfsEnv,
      shellOut: _shellOut,
      tokenize: _tok,
      ctx: _ctx,
      cmds: _cmds,
      audit: null,
      alive: _alive,
    );
  }

  /// Vuelca la salida de un ShellResult en el buffer del terminal.
  void _shellOut(ShellResult r) {
    if (!_alive || !mounted) return;
    for (final l in r.stdout.split('\n')) {
      if (l.isNotEmpty) _out(l, Ln.stdout);
    }
    for (final l in r.stderr.split('\n')) {
      if (l.isNotEmpty) _out(l, Ln.stderr);
    }
  }
}
