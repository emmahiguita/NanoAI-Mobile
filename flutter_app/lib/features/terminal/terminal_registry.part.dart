part of 'terminal_core.dart';

/// Componente registry: mantiene las operaciones existentes y el dueño de sesión.
mixin _TerminalRegistry on _TerminalStateBase {
  /// Abre un bash interactivo cuando la sesión ya es visible y no compite con un comando inicial.
  @override
  void _autoOpenBash() {
    if (_autoPtyDone || _ptyActive || !_ptyVisible) return;
    if (widget.initialCommand != null && widget.initialCommand!.isNotEmpty) {
      return;
    }
    if (_rootfs?.isInstalled != true && _shell?.initialized != true) return;
    _autoPtyDone = true;
    final bin = (_shell != null && _shell!.usrDir != null)
        ? '${_shell!.usrDir}/bin/bash'
        : 'bash';
    _ptyOpen([bin]);
  }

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

    r('pty', (a, c, o, _) {
      if (a.isEmpty) {
        _ptyOpen(['bash'], o: o);
        return;
      }
      if (a[0] == 'close' || a[0] == 'exit') {
        _ptyClose();
        o('PTY cerrado.', Ln.info);
        return;
      }
      _ptyOpen(a, o: o);
    });
    r('agy', (a, c, o, _) {
      AgySessionHelper.ensureSpanishConfig(_baseDir);
      final sub = a.isNotEmpty ? a.first.toLowerCase() : '';
      if (sub == 'cerrar-sesion' || sub == 'logout') {
        AgySessionHelper.logoutAndClearSession(_baseDir);
        o(
          '✓ Sesión de Antigravity CLI cerrada correctamente.',
          Ln.success,
        );
        _ptyOpen([
          'bash',
          '-c',
          'echo "✓ Sesión de Antigravity cerrada. Escribe agy para iniciar con otra cuenta."; exec bash',
        ], o: o);
        return;
      }
      if (sub == 'cambiar-cuenta' || sub == 'login') {
        AgySessionHelper.logoutAndClearSession(_baseDir);
        o(
          '↻ Abriendo Antigravity CLI para iniciar sesión con otra cuenta de Google...',
          Ln.info,
        );
        _ptyOpen(['bash', '-c', 'agy 2>/dev/null; exec bash'], o: o);
        return;
      }
      final cmdLine = a.isEmpty ? 'agy' : 'agy ${a.join(' ')}';
      _ptyOpen(['bash', '-c', '$cmdLine 2>/dev/null; exec bash'], o: o);
    });
    r('antigravity', (a, c, o, af) => _cmds['agy']!(a, c, o, af));
  }
}
