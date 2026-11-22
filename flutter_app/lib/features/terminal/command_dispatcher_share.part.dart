part of 'command_dispatcher.dart';

/// Comando `share`: servidor HTTP local temporal sobre Python del rootfs.
///
/// QUÉ HACE: inicia, consulta o detiene `python3 -m http.server` sirviendo el
/// directorio actual del terminal en la red LAN.
/// CÓMO FUNCIONA: lanza el proceso rastreado con `trackTag: 'share_http'` para
/// poder detenerlo con `share stop` o automáticamente en `CommandDispatcher.dispose()`.
extension _CommandDispatcherShare on CommandDispatcher {
  void _registerShareCommand() {
    registerCommand('share', (a, c, o, af) {
      if (a.contains('stop')) {
        if (_shareRunning) {
          _shareRunning = false;
          _sharePort = null;
          shell?.killTracked('share_http');
          o('Servidor HTTP detenido.', Ln.info);
        } else {
          o('No hay servidor HTTP en ejecución.', Ln.info);
        }
        return;
      }
      if (a.contains('status')) {
        if (_shareRunning) {
          o('Servidor HTTP activo en puerto $_sharePort.', Ln.success);
        } else {
          o('Servidor HTTP detenido.', Ln.info);
        }
        return;
      }
      final usr = getUsrDir();
      final port = int.tryParse(a.firstOrNull ?? '') ?? 8080;
      final cwd = c.cwd.isNotEmpty ? c.cwd : getBaseDir();
      o('Iniciando HTTP server en puerto $port...', Ln.info);
      final env = rootfsEnv(ldPreload: 'libnanoroot.so');
      _shareRunning = true;
      _sharePort = port;
      shell
          ?.stream(
            '$usr/bin/python3',
            ['-m', 'http.server', '$port', '--directory', cwd],
            env: env,
            trackTag: 'share_http',
            timeout: const Duration(days: 365),
            onOut: (l) => o(l, Ln.stdout),
            onErr: (l) => o(l, Ln.stderr),
          )
          .then((_) {
            _shareRunning = false;
            _sharePort = null;
          });
      _getIp().then((ip) {
        if (ip != null) {
          o('  http://$ip:$port', Ln.success);
          o('  Usa "share stop" para detener el servidor.', Ln.info);
        }
      });
    });
  }
}
