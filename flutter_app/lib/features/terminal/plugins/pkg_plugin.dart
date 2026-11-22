import 'dart:io';
import '../terminal_types.dart';
import '../terminalservices.dart';

/// Plugin de gestores de paquetes reales del rootfs (`pkg`, `apt`, `pip`, `npm`, `cargo`, `gem`).
///
/// QUÉ HACE: ejecuta el binario real dentro del rootfs instalado (`libnanoroot.so`)
/// o informa explícitamente que falta instalar el rootfs sin simular paquetes.
class PkgPlugin {
  static const _rootfsMissing =
      'rootfs no instalado. Ejecuta "bootstrap" primero.';

  /// Registra los comandos de paquetería en la sesión de terminal.
  void register(void Function(String, CmdFn) r, TerminalServices s) {
    void runBin(
      String cmd,
      List<String> a,
      void Function(String, Ln) o, {
      bool useWorker = false,
      bool checkExists = false,
    }) {
      if (s.shell != null &&
          s.shell!.initialized &&
          s.rootfs?.isInstalled == true) {
        final binPath = '${s.rootfs!.usrDir}/bin/$cmd';
        if (checkExists && !File(binPath).existsSync()) {
          o('$cmd: binario no instalado en el rootfs.', Ln.stderr);
          return;
        }
        final env = s.rootfsEnv(ldPreload: 'libnanoroot.so');
        if (useWorker) {
          s.shell!
              .execRootfsWorker(binPath, a, env: env, ldPreload: 'libnanoroot.so')
              .then((wr) {
                if (wr != null) {
                  if (wr.stdout.isNotEmpty) o(wr.stdout, Ln.stdout);
                  if (wr.stderr.isNotEmpty) o(wr.stderr, Ln.stderr);
                  return;
                }
                s.shell!
                    .execRootfs(binPath, a, env: env, ldPreload: 'libnanoroot.so')
                    .then((r2) {
                      if (r2.stdout.isNotEmpty) o(r2.stdout, Ln.stdout);
                      if (r2.stderr.isNotEmpty) o(r2.stderr, Ln.stderr);
                    });
              });
          return;
        }
        s.shell!.execRootfs(binPath, a, ldPreload: 'libnanoroot.so').then((wr) {
          if (wr.stdout.isNotEmpty) o(wr.stdout, Ln.stdout);
          if (wr.stderr.isNotEmpty) o(wr.stderr, Ln.stderr);
        });
        return;
      }
      o('$cmd: $_rootfsMissing', Ln.stderr);
    }

    r('pkg', (a, c, o, af) => runBin('pkg', a, o, useWorker: true));
    r('apt', (a, c, o, af) => runBin('apt', a, o, useWorker: true));
    r('pip', (a, c, o, af) => runBin('pip', a, o));
    r('npm', (a, c, o, af) => runBin('npm', a, o));
    r('cargo', (a, c, o, af) => runBin('cargo', a, o, checkExists: true));
    r('gem', (a, c, o, af) => runBin('gem', a, o, checkExists: true));
  }
}
