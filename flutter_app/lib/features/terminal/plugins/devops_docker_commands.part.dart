part of 'devops_plugin.dart';

/// Subcomandos reales de contenedores (`docker pull/run/ps/images/rm/stop`).
///
/// QUÉ HACE: delega la gestión de imágenes y contenedores PRoot al `DockerManager`
/// compartido en [TerminalServices].
/// POR QUÉ: mantiene `devops_plugin.dart` enfocado y por debajo de 200 líneas (SRP).
void _registerDockerCommand(void Function(String, CmdFn) r, TerminalServices s) {
  r('docker', (a, c, o, af) {
    final d = s.docker;
    if (d == null) {
      o('docker: runtime no disponible', Ln.stderr);
      return;
    }
    final sub = a.isNotEmpty ? a[0] : '';
    switch (sub) {
      case 'pull':
        if (a.length < 2) {
          o('docker pull <imagen>', Ln.stderr);
          return;
        }
        final img = a[1];
        o('[docker] pull $img...', Ln.header);
        d.pull(img, (line) => o(line, Ln.system));
      case 'run':
        if (a.length < 2) {
          o('docker run <imagen> [cmd...]', Ln.stderr);
          return;
        }
        final img = a[1];
        final cmd = a.sublist(2);
        o('[docker] run $img ${cmd.join(" ")}', Ln.header);
        d
            .run(
              img,
              cmd,
              onOut: (l) => o(l, Ln.stdout),
              onErr: (l) => o(l, Ln.stderr),
            )
            .then((id) {
              if (!s.mounted || id == null) return;
              o(
                '[docker] container ${id.substring(0, 12)} terminado',
                Ln.success,
              );
            });
      case 'ps':
        final containers = d.ps();
        if (containers.isEmpty) {
          o('No hay contenedores activos.', Ln.info);
          return;
        }
        o('CONTAINER ID   IMAGE       STATUS    CREATED', Ln.header);
        for (final item in containers) {
          o(
            '${item['id']}  ${item['image']}  ${item['status']}  ${item['created']}',
            Ln.stdout,
          );
        }
      case 'images':
        final imgs = d.images();
        if (imgs.isEmpty) {
          o('No hay imagenes. Usa "docker pull <imagen>".', Ln.info);
          return;
        }
        o('IMAGE           LAYERS', Ln.header);
        for (final i in imgs) {
          o('${i['name']}  ${i['layers']}', Ln.stdout);
        }
      case 'rm':
        if (a.length < 2) {
          o('docker rm <id>', Ln.stderr);
          return;
        }
        final removed = d.rm(a[1]);
        o(
          removed
              ? '[docker] contenedor ${a[1]} eliminado'
              : '[docker] contenedor ${a[1]} no encontrado',
          removed ? Ln.success : Ln.stderr,
        );
      case 'stop':
        if (a.length < 2) {
          o('docker stop <id>', Ln.stderr);
          return;
        }
        final stopped = d.stop(a[1]);
        o(
          stopped
              ? '[docker] contenedor ${a[1]} detenido'
              : '[docker] contenedor ${a[1]} no encontrado',
          stopped ? Ln.success : Ln.stderr,
        );
      default:
        o('docker pull <imagen>      → descargar imagen (ej: alpine)', Ln.info);
        o('docker run <imagen> [cmd] → ejecutar contenedor via proot', Ln.info);
        o('docker ps                 → listar contenedores', Ln.info);
        o('docker images             → listar imagenes', Ln.info);
        o('docker rm <id>            → eliminar contenedor', Ln.info);
        o('docker stop <id>          → detener contenedor', Ln.info);
    }
  });
}
