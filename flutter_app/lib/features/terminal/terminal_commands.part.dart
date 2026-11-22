part of 'terminal_core.dart';

/// Componente commands: mantiene las operaciones existentes y el dueño de sesión.
mixin _TerminalCommands on _TerminalStateBase {
  /// Envía el mismo borrador desde el editor, el teclado físico o la fila PTY.
  @override
  void submitEditorLine(String line) {
    if (!_alive || !mounted || !_ptyVisible) return;
    _in.clear();
    unawaited(executeCommand(line));
  }

  /// Envía interrupción pura (`Ctrl+C` / `0x03`) sin salto de línea extra.
  /// En modo PTY escribe el byte ETX directo al proceso; fuera de PTY detiene
  /// el proceso activo en `RealFsShell` y refleja `^C` en consola.
  @override
  void sendInterrupt() {
    if (!_alive || !mounted || !_ptyVisible) return;
    if (_ptyActive && _pty != null) {
      _pty!.writeBytes(const [0x03]);
      return;
    }
    _realFs.killActiveProcess();
    _out('^C', Ln.stdout);
  }

  /// TER-10 — "usar" un comando de la Noar Library en el terminal activo.
  @override
  void _useCommand(String cmd) {
    if (!_ptyActive) _in.text = cmd;
    unawaited(executeCommand(cmd));
    if (_ptyActive) _fn.requestFocus();
  }

  /// Expone la ejecución de comandos para la Barra Universal y el Panel de
  /// Antigravity en español, interceptando acciones de cuenta (`cerrar-sesion`,
  /// `cambiar-cuenta`) incluso cuando un PTY interactivo está abierto.
  @override
  Future<void> executeCommand(String cmd) async {
    if (!_alive || !mounted) return;
    final trimmed = cmd.trim();
    final nanoCommand = RegExp(r'^(tool|bot)(?:\s|$)').firstMatch(trimmed);
    if (nanoCommand != null) {
      await _runNanoCommand(trimmed, nanoCommand.group(1)!);
      return;
    }
    if (!_ptyActive && trimmed.startsWith('@') && !trimmed.startsWith('@@')) {
      await _runNanoCommand('tool run $trimmed', 'tool');
      return;
    }
    final agyCommand = RegExp(
      r'^(agy|antigravity)(?:\s|$)',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (agyCommand != null) {
      final isBareLaunch = agyCommand.end == trimmed.length;
      final alreadyInAgy = _ptyManager?.isAntigravitySession ?? false;
      if (isBareLaunch && alreadyInAgy) {
        _fn.requestFocus();
        return;
      }
      if (_ptyActive) await _ptyClose();
      await CommandExecutor.execute(trimmed, _execCtx());
      return;
    }
    await CommandExecutor.execute(cmd, _execCtx());
  }

  /// Despacha los comandos propios de Nano antes de escribir en el PTY.
  /// Conserva el proceso interactivo y captura el resultado en su consola.
  Future<void> _runNanoCommand(String command, String name) async {
    final handler = _cmds[name];
    if (handler == null) return;
    try {
      final arguments = LinuxCommandLine.words(command).sublist(1);
      _out('Nano › $command', Ln.prompt);
      final result = handler(arguments, _ctx, _out, _after);
      if (result is Future) await result;
    } on FormatException catch (error) {
      _out(error.message, Ln.stderr);
    } catch (error) {
      _out('$name: $error', Ln.stderr);
    }
  }

  /// Construye el contexto de ejecución del CommandExecutor (T0.1B).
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
