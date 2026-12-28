import '../../../core/services/termux_external_bridge.dart';
import '../terminal_types.dart';
import '../terminalservices.dart';
import 'network_audit_commands.dart';
import 'network_diagnostics.dart';
import 'ripestat_lookup.dart';

/// Network commands: ssh, git, curl, wget, scp, rsync, net, pcap.
class NetworkPlugin {
  void register(void Function(String, CmdFn) r, TerminalServices s) {
    /// Sanitiza argumentos de comandos de red para prevenir inyección
    bool sanitizeNetworkArgs(List<String> args) {
      for (final arg in args) {
        // Bloquear caracteres peligrosos
        if (arg.contains('\n') || arg.contains('\r') || arg.contains('\x00')) {
          return false;
        }
        // Bloquear intentos de command chaining
        if (arg.contains(';') ||
            arg.contains('|') ||
            arg.contains('&') ||
            arg.contains('`')) {
          return false;
        }
        // Bloquear redirecciones de shell
        if (arg.contains('>') || arg.contains('<')) {
          return false;
        }
        // Bloquear subshells
        if (arg.contains(r'$(') || arg.contains(r'${')) {
          return false;
        }
      }
      return true;
    }

    void execNet(String cmd, List<String> a, void Function(String, Ln) o) {
      // Sanitizar argumentos antes de ejecutar
      if (!sanitizeNetworkArgs(a)) {
        o('$cmd: argumentos inválidos detectados', Ln.stderr);
        return;
      }

      if (s.shell != null &&
          s.shell!.initialized &&
          s.rootfs?.isInstalled == true) {
        final binPath = '${s.rootfs!.usrDir}/bin/$cmd';
        s.shell!.execRootfs(binPath, a, ldPreload: 'libnanoroot.so').then((wr) {
          if (wr.stdout.isNotEmpty) o(wr.stdout, Ln.stdout);
          if (wr.stderr.isNotEmpty) o(wr.stderr, Ln.stderr);
        });
        return;
      }
      if (s.shell != null && s.shell!.initialized) {
        s.shell!.toybox([cmd, ...a]).then((wr) {
          if (wr.stdout.isNotEmpty) o(wr.stdout, Ln.stdout);
          if (wr.stderr.isNotEmpty) o(wr.stderr, Ln.stderr);
        });
        return;
      }
      o('$cmd: requiere rootfs. Ejecuta "bootstrap".', Ln.stderr);
    }

    r('ssh', (a, c, o, af) {
      if (a.isEmpty) {
        o('ssh: usage: ssh [user@]host', Ln.stderr);
        return;
      }
      if (s.shell != null &&
          s.shell!.initialized &&
          s.rootfs?.isInstalled == true) {
        execNet('ssh', a, o);
        return;
      }
      // Sin rootfs no hay ssh real: error honesto, nunca un login fingido.
      o('ssh: requiere rootfs o shell real. Ejecuta "bootstrap".', Ln.stderr);
    });

    r('git', (a, c, o, af) {
      if (s.shell != null &&
          s.shell!.initialized &&
          s.rootfs?.isInstalled == true) {
        execNet('git', a, o);
        return;
      }
      if (s.shell != null && s.shell!.initialized) {
        s.shell!.toybox(['git', ...a]).then((wr) {
          if (wr.stdout.isNotEmpty) o(wr.stdout, Ln.stdout);
          if (wr.stderr.isNotEmpty) o(wr.stderr, Ln.stderr);
        });
        return;
      }
      // Sin git real: error honesto, nunca commits/branches inventados.
      o('git: requiere rootfs o shell real. Ejecuta "bootstrap".', Ln.stderr);
    });

    r('curl', (a, c, o, af) => execNet('curl', a, o));
    r('wget', (a, c, o, af) {
      if (s.shell != null && s.shell!.initialized) {
        execNet('wget', a, o);
        return;
      }
      // Sin wget real: error honesto, nunca "transferencia completada" falsa.
      o('wget: requiere rootfs o shell real. Ejecuta "bootstrap".', Ln.stderr);
    });

    r('scp', (a, c, o, af) => execNet('scp', a, o));
    r('rsync', (a, c, o, af) => execNet('rsync', a, o));

    r('net', (a, c, o, af) async {
      final sub = a.isNotEmpty ? a.first.toLowerCase() : 'status';
      switch (sub) {
        case 'status':
          await NetworkDiagnostics.printStatus(o);
          break;
        case 'diagnose':
          final host = a.length > 1 ? a[1] : 'api.github.com';
          await NetworkDiagnostics.diagnose(host, o);
          break;
        case 'capabilities':
        case 'cap':
          await NetworkAuditCommands.printCapabilities(s, o);
          break;
        case 'scan':
          final host = a.length > 1 ? a[1] : '';
          await NetworkAuditCommands.runTcpScan(host, o);
          break;
        case 'termux':
          await _handleTermuxBridge(a.skip(1).toList(), sanitizeNetworkArgs, o);
          break;
        default:
          o(
            'Uso: net status | net diagnose [host] | net capabilities | net scan <host> | net termux [status|run <bin>]',
            Ln.info,
          );
          break;
      }
    });

    r(
      'pcap',
      (a, c, o, af) => NetworkAuditCommands.handlePcapCommand(a, s, o),
    );
    r('ipinfo', (a, c, o, af) async => RipestatLookup.run(a, o));
  }

  /// Conecta el puente real `TermuxExternalBridge` (RUN_COMMAND + salud de procesos) bajo `net termux`.
  Future<void> _handleTermuxBridge(
    List<String> args,
    bool Function(List<String>) sanitize,
    void Function(String, Ln) o,
  ) async {
    final action = args.isNotEmpty ? args.first.toLowerCase() : 'status';
    if (action == 'run') {
      if (args.length < 2) {
        o('Uso: net termux run <binario-o-ruta> [args...]', Ln.stderr);
        return;
      }
      final cmdArgs = args.sublist(1);
      if (!sanitize(cmdArgs)) {
        o('net termux: argumentos inválidos detectados.', Ln.stderr);
        return;
      }
      final rawBin = cmdArgs.first.trim();
      final path = rawBin.startsWith('/')
          ? rawBin
          : '/data/data/com.termux/files/usr/bin/$rawBin';
      final res = await TermuxExternalBridge.runCommand(
        executablePath: path,
        arguments: cmdArgs.sublist(1),
      );
      o(res.message, res.ok ? Ln.success : Ln.stderr);
      return;
    }
    final st = await TermuxExternalBridge.inspect();
    if (st == null) {
      o('net termux: puente Android no disponible en esta plataforma.', Ln.warn);
      return;
    }
    o('=== Puente Termux Externo y Salud de Procesos ===', Ln.header);
    o(TermuxExternalBridge.formatHealthSummary(st), Ln.info);
  }
}
