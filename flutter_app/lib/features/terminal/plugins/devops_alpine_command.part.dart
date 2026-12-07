part of 'devops_plugin.dart';

/// Comando `alpine` en Terminal para gestionar Alpine Linux ARM64 sin root (~3.8 MB).
///
/// QUÉ HACE:
/// Registra `alpine install | shell | run <cmd> | status` sobre [AlpineDistribution]
/// y `ProotManager`, permitiendo instalar paquetes (`apk add python3 nodejs git nmap`)
/// y abrir shells PTY interactivas sin inflar el APK base.
///
/// POR QUÉ:
/// Mantiene `devops_distro_commands.part.dart` por debajo de 199 líneas (SRP).
void _registerAlpineCommand(
  void Function(String, CmdFn) r,
  TerminalServices s,
) {
  r('alpine', (a, c, o, af) {
    final alp = s.alpine;
    if (alp == null) {
      o('alpine: runtime no disponible', Ln.stderr);
      return;
    }
    final sub = a.isNotEmpty ? a[0] : '';
    switch (sub) {
      case 'install':
        alp.isInstalled().then((ok) async {
          if (!s.mounted) return;
          if (ok) {
            o('alpine: ya instalado.', Ln.success);
            return;
          }
          o('[alpine] Descargando Alpine ARM64 (~3.8 MB, SHA-256)...', Ln.header);
          try {
            await alp.install(
              onProgress: (stage, pct) {
                if (!s.mounted) return;
                if (stage == 'done') {
                  o('[alpine] Listo. Usa: alpine shell | alpine run <cmd>', Ln.success);
                } else if (stage == 'error') {
                  o('[alpine] Error instalando rootfs Alpine.', Ln.stderr);
                }
              },
            );
          } catch (e) {
            if (s.mounted) o('[alpine] Error: $e', Ln.stderr);
          }
        });
      case 'shell':
        alp.isInstalled().then((ok) async {
          if (!s.mounted) return;
          if (!ok) {
            o('alpine: no instalado. Ejecuta "alpine install" primero.', Ln.stderr);
            return;
          }
          final p = s.proot;
          final session = await alp.start();
          if (s.openPty != null && p != null && session.rootfsPath.isNotEmpty) {
            final argv = p.buildProotArgs(
              rootfs: session.rootfsPath,
              command: '/bin/sh',
              args: const ['-l'],
            );
            if (argv != null) {
              o('[alpine] Abriendo shell interactiva en PTY (PRoot)...', Ln.header);
              await s.openPty!(argv);
              return;
            }
          }
          o('alpine: PTY o PRoot no disponibles.', Ln.stderr);
        });
      case 'run':
        if (a.length < 2) {
          o('alpine run <comando>', Ln.stderr);
          return;
        }
        alp.isInstalled().then((ok) async {
          if (!s.mounted) return;
          if (!ok) {
            o('alpine: no instalado. Ejecuta "alpine install" primero.', Ln.stderr);
            return;
          }
          final p = s.proot;
          if (p == null) return;
          o('[alpine] ${a.sublist(1).join(" ")}', Ln.system);
          final session = await alp.start();
          final code = await p.exec(
            rootfs: session.rootfsPath,
            command: a[1],
            args: a.sublist(2),
            onOut: (l) => o(l, Ln.stdout),
            onErr: (l) => o(l, Ln.stderr),
          );
          if (code != 0) o('Comando falló con exit code $code', Ln.stderr);
        });
      default:
        alp.isInstalled().then((ok) {
          if (!s.mounted) return;
          o('alpine install | shell | run <cmd>', Ln.info);
          o('  Instalado: ${ok ? "SI" : "NO"}', ok ? Ln.success : Ln.warn);
        });
    }
  });
}
