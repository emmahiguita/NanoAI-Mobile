import 'dart:io';
import 'dart:math';

import 'docker_models.dart';
import '../../features/terminal/i_bin_executor.dart';

/// Almacenamiento local de contenedores y extracción de capas tar en `rootfs`.
///
/// Separa la persistencia en disco (`files/nano/containers/`) y la ejecución de
/// `tar` de la orquestación de ciclo de vida en [DockerManager].
class DockerContainerStore {
  final IBinExecutor _shell;
  final void Function(String msg) _log;
  final Random _rng = Random();

  DockerContainerStore({
    required IBinExecutor shell,
    required void Function(String msg) log,
  })  : _shell = shell,
        _log = log;

  /// Restaura en [target] los contenedores persistidos bajo [containersDir].
  ///
  /// Omite carpetas auxiliares (como `_layers` o nombres vacíos) y marca
  /// cada contenedor restaurado como `exited` hasta una nueva ejecución.
  void loadPersistedContainers(
    String containersDir,
    Map<String, DockerContainer> target,
  ) {
    try {
      final dir = Directory(containersDir);
      if (!dir.existsSync()) return;
      for (final entry in dir.listSync()) {
        if (entry is! Directory || entry.path.endsWith('_layers')) continue;
        final id = entry.path.split('/').last.split('\\').last;
        if (id.isEmpty || id.startsWith('_')) continue;
        final rootfs = '${entry.path}/rootfs';
        if (!Directory(rootfs).existsSync()) continue;
        target[id] = DockerContainer(
          id: id,
          image: 'persisted',
          rootfs: rootfs,
          cmd: ['/bin/sh'],
          created: entry.statSync().modified,
        )
          ..status = 'exited'
          ..exitCode = 0;
      }
      _log('Loaded ${target.length} persisted containers');
    } catch (e) {
      _log('_loadState error: $e');
    }
  }

  /// Extrae secuencialmente cada capa `.tar` de [layers] dentro de [rootfs].
  ///
  /// Retorna `false` si `tar` falla, evitando arrancar un `proot` corrupto.
  Future<bool> extractLayers(
    List<String> layers,
    String rootfs,
    void Function(String line)? onErr,
  ) async {
    for (final layerPath in layers) {
      _log('  Extrayendo capa: $layerPath');
      final res = await _shell.bash(
        'tar -xf "$layerPath" -C "$rootfs"',
        timeout: const Duration(minutes: 2),
      );
      if (res.exitCode != 0) {
        onErr?.call('Error extrayendo capa: ${res.stderr}');
        _log('Layer extract failed: ${res.stderr}');
        return false;
      }
    }
    return true;
  }

  /// Elimina de forma segura un directorio temporal o de contenedor.
  void deleteDirSafe(String path) {
    try {
      Directory(path).deleteSync(recursive: true);
    } catch (_) {}
  }

  /// Genera un identificador hexadecimal de 64 caracteres compatible con Docker.
  String generateId() {
    final bytes = List<int>.generate(32, (_) => _rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
