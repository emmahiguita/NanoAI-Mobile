import 'dart:io';
import '../terminal_types.dart';
import '../terminalservices.dart';
import '../../../core/services/kali_manager.dart';

part 'devops_docker_commands.part.dart';
part 'devops_distro_commands.part.dart';
part 'devops_alpine_command.part.dart';

/// Plugin DevOps de la terminal (`docker`, `kali`, `ubuntu`, `alpine`, `pty`, TUIs y `script`).
///
/// QUÉ HACE: coordina el registro de comandos DevOps reales sin stubs simulados.
/// CÓMO FUNCIONA: delega contenedores en `_registerDockerCommand` y distribuciones
/// PRoot en `_registerDistroCommands`; aquí conserva atajos interactivos PTY y `script`.
class DevOpsPlugin {
  static const _interactiveTools = [
    'vim',
    'vi',
    'nano',
    'python',
    'python3',
    'htop',
    'less',
    'more',
    'man',
    'mc',
    'lynx',
  ];

  /// Registra todos los comandos DevOps y utilidades interactivas PTY.
  void register(void Function(String, CmdFn) r, TerminalServices s) {
    _registerDockerCommand(r, s);
    _registerDistroCommands(r, s);
    _registerAlpineCommand(r, s);

    r('pty', (a, c, o, af) {
      if (s.rootfs?.usrDir == null) {
        o('pty: rootfs no instalado', Ln.stderr);
        return;
      }
      // Sobrescrito por terminal_core._buildRegistry con `_ptyOpen` real.
      o('pty: gestor de sesiones no disponible en este contexto', Ln.stderr);
    });

    for (final inter in _interactiveTools) {
      r(inter, (a, c, o, af) {
        final usr = s.rootfs?.usrDir;
        if (usr == null) {
          o('$inter: rootfs no instalado', Ln.stderr);
          return;
        }
        // python/python3 con argumentos corre en modo batch si no es REPL interactivo.
        if ((inter == 'python' || inter == 'python3') &&
            a.isNotEmpty &&
            s.shell != null &&
            s.shell!.initialized) {
          final bin = '$usr/bin/$inter';
          if (File(bin).existsSync()) {
            s.shell!.execRootfs(bin, a, ldPreload: 'libnanoroot.so').then((wr) {
              if (wr.stdout.isNotEmpty) o(wr.stdout, Ln.stdout);
              if (wr.stderr.isNotEmpty) o(wr.stderr, Ln.stderr);
            });
            return;
          }
        }
        if (s.openPty != null) {
          s.openPty!([inter, ...a]);
          return;
        }
        o('$inter: requiere PTY activo. Usa "pty $inter"', Ln.info);
      });
    }

    r('script', (a, c, o, af) {
      if (a.isEmpty) {
        o('script: uso: script cmd1; cmd2; cmd3...', Ln.stderr);
        return;
      }
      if (s.shell != null && s.shell!.initialized) {
        s.shell!.toybox(['ash', '-c', a.join(' ')]).then((wr) {
          if (wr.stdout.isNotEmpty) o(wr.stdout, Ln.stdout);
          if (wr.stderr.isNotEmpty) o(wr.stderr, Ln.stderr);
        });
        return;
      }
      o('script: requiere shell real. Ejecuta "bootstrap".', Ln.stderr);
    });
  }
}
