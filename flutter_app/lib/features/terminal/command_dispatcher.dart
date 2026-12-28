import 'dart:io';
import 'i_bin_executor.dart';
import '../../core/services/terminal_audit_logger.dart';
import 'local_cli_registry.dart';
import 'terminal_types.dart';

part 'command_dispatcher_device.part.dart';
part 'command_dispatcher_share.part.dart';
part 'command_dispatcher_sshd.part.dart';

typedef SyncProcessRunner =
    ProcessResult Function(
      String executable,
      List<String> arguments, {
      bool runInShell,
    });

/// Despachador de comandos específicos del dispositivo y servicios locales.
///
/// QUÉ HACE: registra y ejecuta comandos propios que no viven en `terminal_core`
/// (`battery`, `wifi`, `weather`, `share`, `sshd`, `code`) y garantiza el cierre
/// de sus daemons rastreados al cerrar la pestaña (`dispose`).
/// CÓMO FUNCIONA: divide diagnóstico, HTTP (`share`) y SSH (`sshd`) en partes
/// dedicadas (< 200 líneas) con responsabilidad única.
class CommandDispatcher {
  final Map<String, CmdFn> _cmds = {};
  bool _built = false;

  final IBinExecutor? shell;
  final TerminalAuditLogger? logger;
  final TerminalCtx ctx;
  final void Function(String, Ln) out;
  final String Function() getBaseDir;
  final String Function() getUsrDir;
  final Map<String, String> Function({
    String? ldPreload,
    Map<String, String>? extra,
  })
  rootfsEnv;
  final SyncProcessRunner runProcessSync;

  bool _shareRunning = false;
  int? _sharePort;
  bool _sshdRunning = false;

  CommandDispatcher({
    required this.ctx,
    required this.out,
    required this.getBaseDir,
    required this.getUsrDir,
    required this.rootfsEnv,
    SyncProcessRunner? runProcessSync,
    this.shell,
    this.logger,
  }) : runProcessSync = runProcessSync ?? _defaultRunProcessSync;

  static ProcessResult _defaultRunProcessSync(
    String executable,
    List<String> arguments, {
    bool runInShell = false,
  }) => Process.runSync(executable, arguments, runInShell: runInShell);

  void registerCommand(String name, CmdFn fn) => _cmds[name] = fn;

  /// Inicializa una sola vez el mapa de comandos del despachador.
  void buildRegistry() {
    if (_built) return;
    _built = true;
    _registerDeviceCommands();
    _registerShareCommand();
    _registerSshdCommand();
    LocalCliRegistry.registerTerminalCommands(registerCommand, runProcessSync);
    registerCommand('code', (a, c, o, af) {
      final bin = Platform.isWindows ? 'code.cmd' : 'code-server';
      final probe = Platform.isWindows
          ? runProcessSync('where.exe', [bin])
          : runProcessSync('sh', ['-c', 'command -v code-server || command -v code']);
      final found = probe.exitCode == 0 ? (probe.stdout as String).trim() : '';
      if (found.isEmpty) {
        o('code: no instalado en este entorno ($bin).', Ln.warn);
        o('  Instala VS Code / code-server y reintenta.', Ln.info);
        return;
      }
      o('VS Code detectado: $found', Ln.success);
      if (a.isNotEmpty) {
        final target = a.join(' ');
        final res = runProcessSync(
          Platform.isWindows ? 'cmd.exe' : found.split('\n').first.trim(),
          Platform.isWindows ? ['/c', bin, ...a] : a,
        );
        if (res.exitCode != 0) {
          o('code: fallo al abrir $target (${res.stderr})', Ln.stderr);
        }
      }
    });
  }

  /// Detiene los daemons rastreados (`share_http`, `sshd_daemon`) al cerrar la pestaña.
  void dispose() {
    if (_shareRunning) {
      _shareRunning = false;
      _sharePort = null;
      shell?.killTracked('share_http');
    }
    if (_sshdRunning) {
      _sshdRunning = false;
      shell?.killTracked('sshd_daemon');
    }
  }

  /// Ejecuta el comando si existe en este despachador; devuelve `false` si no aplica.
  bool dispatch(String cmd, List<String> args, {String? traceId}) {
    logger?.event(
      'dispatch.start',
      layer: 'dispatcher',
      traceId: traceId,
      command: cmd,
      argv: [cmd, ...args],
    );
    final fn = _cmds[cmd];
    if (fn != null) {
      return _invoke(
        fn,
        cmd,
        args,
        traceId: traceId,
        owner: 'CommandDispatcher',
      );
    }
    logger?.event(
      'dispatch.miss',
      layer: 'dispatcher',
      traceId: traceId,
      command: cmd,
    );
    return false;
  }

  bool _invoke(
    CmdFn fn,
    String cmd,
    List<String> args, {
    String? traceId,
    required String owner,
  }) {
    try {
      fn(args, ctx, out, (d, cb) {});
      logger?.event(
        'dispatch.ok',
        layer: 'dispatcher',
        traceId: traceId,
        command: cmd,
        data: {'owner': owner},
      );
      return true;
    } catch (e, st) {
      logger?.event(
        'dispatch.error',
        layer: 'dispatcher',
        traceId: traceId,
        command: cmd,
        error: e,
        stackTrace: st,
        data: {'owner': owner},
      );
      rethrow;
    }
  }

  void _emitIp(void Function(String, Ln) writer) {
    _getIp().then((ip) {
      if (ip != null) writer('  IP: $ip', Ln.info);
    });
  }

  Future<String?> _getIp() async {
    try {
      for (final iface in await NetworkInterface.list()) {
        for (final addr in iface.addresses) {
          if (addr.type == InternetAddressType.IPv4 && !addr.isLoopback) {
            return addr.address;
          }
        }
      }
    } catch (_) {}
    return null;
  }
}
