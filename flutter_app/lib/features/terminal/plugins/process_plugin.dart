import 'dart:io';
import '../../../core/services/proc_fs.dart';
import '../terminal_types.dart';
import '../terminalservices.dart';

/// Plugin de inspección y control de procesos reales (`ps`, `kill`, `htop`, `pstree`, `jobs`, `sudo`).
///
/// QUÉ HACE: delega en `toybox` real y `/proc` (`ProcFs`) sin tablas simuladas.
/// POR QUÉ: elimina la antigua indirección a `ctx.procs` (stub sin lógica).
class ProcessPlugin {
  /// Registra los comandos de procesos en el mapa de la terminal.
  void register(void Function(String, CmdFn) r, TerminalServices s) {
    void runToybox(String cmd, List<String> a, void Function(String, Ln) o) {
      if (s.shell != null && s.shell!.initialized) {
        s.shell!.toybox([cmd, ...a]).then((wr) {
          if (wr.stdout.isNotEmpty) o(wr.stdout, Ln.stdout);
          if (wr.stderr.isNotEmpty) o(wr.stderr, Ln.stderr);
        });
        return;
      }
      o('$cmd: rootfs no instalado', Ln.stderr);
    }

    r('ps', (a, c, o, af) => runToybox('ps', a, o));
    r('kill', (a, c, o, af) => runToybox('kill', a, o));
    r('pstree', (a, c, o, af) => runToybox('pstree', a, o));

    r('htop', (a, c, o, af) {
      if (s.rootfs?.isInstalled == true) {
        o('htop: requiere PTY activo. Usa "pty htop".', Ln.stderr);
        return;
      }
      runToybox('htop', const [], o);
    });

    r('jobs', (a, c, o, af) {
      final ownPid = pid;
      final ownStat = ProcFs.pidStat(ownPid);
      final ownPpid = ownStat['ppid'] as int? ?? 0;
      o('JOBS (procesos del grupo actual):', Ln.header);
      var jobNum = 1;
      for (final p in ProcFs.listPids()) {
        final stat = ProcFs.pidStat(p);
        final ppid = stat['ppid'] as int? ?? 0;
        if (ppid == ownPpid || ppid == ownPid) {
          final name = stat['name'] as String? ?? '?';
          final state = stat['state'] as String? ?? '?';
          o('[$jobNum] $state  $p  $name', Ln.stdout);
          jobNum++;
        }
      }
      if (jobNum == 1) o('  (sin procesos background)', Ln.info);
    });

    r('sudo', (a, c, o, af) {
      if (a.isEmpty) {
        o('sudo: uso: sudo <comando>', Ln.stderr);
        return;
      }
      o(
        'sudo: sin root real. Usa "! ${a.join(" ")}" para ejecución real.',
        Ln.stderr,
      );
    });
  }
}
