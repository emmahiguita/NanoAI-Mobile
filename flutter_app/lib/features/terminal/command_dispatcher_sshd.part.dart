part of 'command_dispatcher.dart';

/// Comando `sshd`: servidor SSH endurecido con verificación de llaves públicas.
///
/// QUÉ HACE: gestiona `sshd` en el puerto 8022 (`start`, `stop`, `status`,
/// `keygen`, `revoke`).
/// POR QUÉ: bloquea el arranque sin `~/.ssh/authorized_keys` (salvo `--insecure`)
/// y usa `trackTag: 'sshd_daemon'` para garantizar limpieza al cerrar la pestaña.
extension _CommandDispatcherSshd on CommandDispatcher {
  void _registerSshdCommand() {
    registerCommand('sshd', (a, c, o, af) {
      final usr = getUsrDir();
      final base = getBaseDir();
      final authKeys = File('$base/home/.ssh/authorized_keys');
      final hostKey = File('$usr/etc/ssh/ssh_host_ed25519_key');

      if (a.contains('stop')) {
        if (_sshdRunning) {
          _sshdRunning = false;
          shell?.killTracked('sshd_daemon');
          o('Servidor SSH detenido.', Ln.info);
        } else {
          o('No hay servidor SSH en ejecución.', Ln.info);
        }
        return;
      }
      if (a.contains('status')) {
        o(
          _sshdRunning
              ? 'Servidor SSH activo en puerto 8022.'
              : 'Servidor SSH detenido.',
          _sshdRunning ? Ln.success : Ln.info,
        );
        final hasKeys =
            authKeys.existsSync() &&
            authKeys.readAsStringSync().trim().isNotEmpty;
        o(
          '  Autenticación por llave: ${hasKeys ? "CONFIGURADA" : "NO DETECTADA"}',
          hasKeys ? Ln.success : Ln.warn,
        );
        return;
      }
      if (a.contains('keygen')) {
        o('Generando claves de host SSH en el rootfs...', Ln.info);
        shell?.execRootfs('$usr/bin/ssh-keygen', ['-A']).then((r) {
          if (r.exitCode == 0) {
            o('Claves de host generadas correctamente.', Ln.success);
          } else {
            o('Fallo al generar claves de host: ${r.stderr}', Ln.stderr);
          }
        });
        return;
      }
      if (a.contains('revoke')) {
        if (authKeys.existsSync()) {
          try {
            authKeys.deleteSync();
            o(
              'Claves autorizadas revocadas (~/.ssh/authorized_keys eliminado).',
              Ln.warn,
            );
          } catch (e) {
            o('Error al revocar claves: $e', Ln.stderr);
          }
        }
        if (_sshdRunning) {
          _sshdRunning = false;
          shell?.killTracked('sshd_daemon');
          o('Servidor SSH detenido.', Ln.info);
        }
        return;
      }
      if (a.contains('start')) {
        final hasAuth =
            authKeys.existsSync() &&
            authKeys.readAsStringSync().trim().isNotEmpty;
        if (!hasAuth && !a.contains('--insecure')) {
          o('sshd: Bloqueado por seguridad.', Ln.stderr);
          o(
            '  No se detectaron claves públicas en ~/.ssh/authorized_keys.',
            Ln.warn,
          );
          o(
            '  Configura tu clave pública o usa: sshd start --insecure',
            Ln.info,
          );
          return;
        }
        // Espera a que ssh-keygen -A termine antes de lanzar sshd para evitar
        // condición de carrera donde sshd aborta por ausencia de host keys.
        Future<void> launchDaemon() async {
          if (!hostKey.existsSync()) {
            o(
              'sshd: Claves de host no encontradas. Generando con ssh-keygen -A...',
              Ln.info,
            );
            final keygen = await shell?.execRootfs('$usr/bin/ssh-keygen', ['-A']);
            if (keygen != null && keygen.exitCode != 0) {
              o('sshd: falló ssh-keygen (${keygen.stderr}).', Ln.stderr);
              return;
            }
          }
          o('Iniciando sshd en puerto 8022...', Ln.info);
          _sshdRunning = true;
          shell
              ?.stream(
                '$usr/bin/sshd',
                ['-D', '-p', '8022'],
                env: rootfsEnv(ldPreload: 'libnanoroot.so'),
                trackTag: 'sshd_daemon',
                timeout: const Duration(days: 365),
                onOut: (l) => o(l, Ln.stdout),
                onErr: (l) => o(l, Ln.stderr),
              )
              .then((_) => _sshdRunning = false);
          final ip = await _getIp();
          if (ip != null) {
            o('  ssh -p 8022 nanoai@$ip', Ln.success);
            o(
              '  Usa "sshd stop" para detener o "sshd revoke" para revocar acceso.',
              Ln.info,
            );
          }
        }

        launchDaemon();
        return;
      }
      o('=== SSH Server (Seguridad Endurecida) ===', Ln.header);
      o('  sshd start | stop | status | keygen | revoke', Ln.info);
    });
  }
}
