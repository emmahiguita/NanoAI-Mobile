part of 'devops_plugin.dart';

/// Comandos de distribuciones Linux en PRoot (`kali` y `ubuntu`).
///
/// QUÉ HACE: permite instalar/auditar Kali y abrir shells interactivas PTY o
/// ejecutar comandos puntuales dentro de Kali y Ubuntu ARM64.
/// POR QUÉ: aísla el ciclo de vida de distribuciones PRoot para mantener cada
/// archivo por debajo de 200 líneas con responsabilidad única.
void _registerDistroCommands(
  void Function(String, CmdFn) r,
  TerminalServices s,
) {
  _registerKaliCommand(r, s);
  _registerUbuntuCommand(r, s);
}

void _registerKaliCommand(void Function(String, CmdFn) r, TerminalServices s) {
  r('kali', (a, c, o, af) {
    final k = s.kali;
    final sub = a.isNotEmpty ? a[0] : '';
    switch (sub) {
      case 'install':
        if (k == null) {
          o('kali: manager no disponible', Ln.stderr);
          return;
        }
        if (k.isInstalled) {
          o('kali: ya instalado en ${k.kaliRoot}', Ln.success);
          return;
        }
        if (k.isDownloading) {
          o('kali: descarga en progreso...', Ln.info);
          return;
        }
        o('[kali] Descargando Kali Linux ARM64 (~200 MB)...', Ln.header);
        o('  URL: ${KaliManager.rootfsUrl}', Ln.info);
        k.install((stage, pct) {
          if (!s.mounted) return;
          if (stage == 'download' && pct < 100 && pct % 20 == 0) {
            o('[kali] descargando... $pct%', Ln.system);
          } else if (stage == 'extract' && pct < 100) {
            o('[kali] extrayendo rootfs...', Ln.system);
          } else if (stage == 'done') {
            o('[kali] Instalacion completa. Kali Linux ARM64 listo.', Ln.success);
            o('  Usa: kali shell | kali run <cmd> | kali audit', Ln.info);
          } else if (stage == 'error') {
            o(
              '[kali] Fallo la instalacion. Verifica conexion y espacio (~300 MB libres).',
              Ln.stderr,
            );
          }
        });
      case 'shell':
        if (k == null || !k.isInstalled) {
          o('kali: no instalado. Ejecuta "kali install" primero.', Ln.stderr);
          return;
        }
        final kp = s.proot;
        final kaliRoot = k.kaliRoot;
        if (s.openPty != null && kp != null && kaliRoot != null) {
          final prootArgv = kp.buildProotArgs(
            rootfs: kaliRoot,
            command: File('$kaliRoot/bin/bash').existsSync()
                ? '/bin/bash'
                : '/bin/sh',
            args: const [],
          );
          if (prootArgv != null) {
            o('[kali] Abriendo shell interactiva en PTY (PRoot)...', Ln.header);
            s.openPty!(prootArgv);
            return;
          }
        }
        o('[kali] Shell interactiva (Kali ARM64 via proot)', Ln.header);
        k.shell(onOut: (l) => o(l, Ln.stdout), onErr: (l) => o(l, Ln.stderr));
      case 'run':
        if (a.length < 2) {
          o('kali run <comando>', Ln.stderr);
          return;
        }
        if (k == null || !k.isInstalled) {
          o('kali: no instalado.', Ln.stderr);
          return;
        }
        o('[kali] ${a.sublist(1).join(" ")}', Ln.system);
        k.run(
          a[1],
          a.sublist(2),
          onOut: (l) => o(l, Ln.stdout),
          onErr: (l) => o(l, Ln.stderr),
        );
      case 'audit':
        if (k == null || !k.isInstalled) {
          o('kali: no instalado.', Ln.stderr);
          return;
        }
        o('[kali] ${k.coverageSummary()}', Ln.header);
        final audit = k.auditTools();
        for (final group in KaliManager.auditGroups.entries) {
          o('  ${group.key}:', Ln.info);
          for (final tool in group.value) {
            final ok = audit[tool] == true;
            o('    ${ok ? "[x]" : "[ ]"} $tool', ok ? Ln.success : Ln.warn);
          }
        }
        final missing = k.missingTools();
        o(
          missing.isEmpty
              ? '[kali] inventario completo dentro del catálogo auditado.'
              : '[kali] faltan ${missing.length} herramientas: ${missing.take(20).join(", ")}${missing.length > 20 ? "…" : ""}',
          missing.isEmpty ? Ln.success : Ln.warn,
        );
      default:
        o('kali install | shell | run <cmd> | audit', Ln.info);
        if (k != null) {
          o(
            '  Instalado: ${k.isInstalled ? "SI" : "NO"} (${k.kaliRoot ?? "?"})',
            k.isInstalled ? Ln.success : Ln.warn,
          );
        }
    }
  });
}

void _registerUbuntuCommand(
  void Function(String, CmdFn) r,
  TerminalServices s,
) {
  r('ubuntu', (a, c, o, af) {
    final u = s.ubuntu;
    if (u == null) {
      o('ubuntu: runtime no disponible', Ln.stderr);
      return;
    }
    final sub = a.isNotEmpty ? a[0] : '';
    switch (sub) {
      case 'shell':
        u.isInstalled().then((ok) async {
          if (!s.mounted) return;
          if (!ok) {
            o('ubuntu: no instalado. Instálalo desde Nano Linux.', Ln.stderr);
            return;
          }
          final up = s.proot;
          final session = await u.start();
          final uRoot = session.rootfsPath;
          if (s.openPty != null && up != null) {
            final prootArgv = up.buildProotArgs(
              rootfs: uRoot,
              command: File('$uRoot/bin/bash').existsSync()
                  ? '/bin/bash'
                  : '/bin/sh',
              args: const [],
            );
            if (prootArgv != null) {
              o('[ubuntu] Abriendo shell interactiva en PTY (PRoot)...', Ln.header);
              s.openPty!(prootArgv);
              return;
            }
          }
          o('ubuntu: PTY o PRoot no disponibles.', Ln.stderr);
        });
      case 'run':
        if (a.length < 2) {
          o('ubuntu run <comando>', Ln.stderr);
          return;
        }
        u.isInstalled().then((ok) async {
          if (!s.mounted) return;
          if (!ok) {
            o('ubuntu: no instalado. Instálalo desde Nano Linux.', Ln.stderr);
            return;
          }
          final up = s.proot;
          if (up == null) return;
          o('[ubuntu] ${a.sublist(1).join(" ")}', Ln.system);
          final session = await u.start();
          final exitCode = await up.exec(
            rootfs: session.rootfsPath,
            command: a[1],
            args: a.sublist(2),
            onOut: (l) => o(l, Ln.stdout),
            onErr: (l) => o(l, Ln.stderr),
          );
          if (exitCode != 0) o('Comando falló con exit code $exitCode', Ln.stderr);
        });
      default:
        o('ubuntu shell | run <cmd> (instalar desde Nano Linux)', Ln.info);
    }
  });
}
