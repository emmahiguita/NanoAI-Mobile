import 'dart:async';
import 'dart:io';

import 'docker_models.dart';
import 'docker_registry_client.dart';
import 'docker_store.dart';
import 'nano_runtime_api.dart';
import 'proot_manager.dart';
import '../../features/terminal/i_bin_executor.dart';

/// Runtime ligero compatible con Docker (sin daemon) sobre `proot` y Docker Hub v2.
///
/// Gestiona el ciclo de vida de contenedores (`init`, `pull`, `run`, `ps`,
/// `images`, `stop`, `rm`) delegando la red a [DockerRegistryClient] y el
/// almacenamiento/extracción de capas en disco a [DockerContainerStore].
class DockerManager {
  final ProotManager _proot;
  late final DockerRegistryClient _registry;
  late final DockerContainerStore _store;

  String? _containersDir;
  final Map<String, DockerContainer> _containers = {};
  final Map<String, DockerImage> _images = {};

  final void Function(String msg)? onLog;
  bool _initialized = false;

  /// Indica si `init()` resolvió `_containersDir` correctamente.
  bool get isInitialized => _initialized;

  DockerManager({
    required ProotManager proot,
    required IBinExecutor shell,
    this.onLog,
    DockerRegistryClient? registryClient,
    DockerContainerStore? store,
  }) : _proot = proot {
    _registry = registryClient ?? DockerRegistryClient(log: log);
    _store = store ?? DockerContainerStore(shell: shell, log: log);
  }

  /// Inicializa el directorio `files/nano/containers/` y restaura contenedores previos.
  Future<void> init() async {
    try {
      final base = await NanoRuntimeApi.instance.getFilesDir();
      if (base != null && base.isNotEmpty) {
        _containersDir = '$base/containers';
        Directory(_containersDir!).createSync(recursive: true);
        _store.loadPersistedContainers(_containersDir!, _containers);
        _initialized = true;
      } else {
        log('[docker] init: getFilesDir returned null/empty — containers disabled');
      }
    } catch (e) {
      log('[docker] init failed: $e — containers disabled');
    }
  }

  bool _checkInit(String caller) {
    if (!_initialized || _containersDir == null) {
      log('[docker] $caller: manager not initialized — call init() first');
      return false;
    }
    return true;
  }

  /// Descarga una imagen ARM64 desde Docker Hub Registry v2.
  Future<bool> pull(String image, void Function(String line) onProgress) async {
    if (!_checkInit('pull')) return false;
    final ref = DockerImageRef.parse(image);
    final token = await _registry.getAuthToken(ref.name);
    if (token == null) {
      onProgress('Error: no se pudo autenticar con Docker Hub');
      return false;
    }

    onProgress('Obteniendo manifiesto para $image (linux/arm64)...');
    final manifest = await _registry.getArm64Manifest(ref, token);
    if (manifest == null) {
      onProgress('Error: imagen no encontrada o no disponible para ARM64');
      return false;
    }

    final layers = manifest['layers'] as List? ?? [];
    onProgress('Capas a descargar: ${layers.length}');
    final layerPaths = <String>[];
    for (var i = 0; i < layers.length; i++) {
      final layer = layers[i];
      final digest = layer['digest'] as String;
      final size = layer['size'] as int? ?? 0;
      onProgress(
        '[${i + 1}/${layers.length}] $digest '
        '(${(size / 1e6).toStringAsFixed(1)} MB)',
      );
      final path = await _registry.downloadLayer(
        containersDir: _containersDir!,
        repo: ref.name,
        digest: digest,
        token: token,
        onProgress: (pct) {
          if (pct % 25 == 0) onProgress('  descargando... $pct%');
        },
      );
      if (path == null) {
        onProgress('Error descargando capa $digest');
        return false;
      }
      layerPaths.add(path);
    }

    _images[image] = DockerImage(
      name: ref.name,
      tag: ref.tag,
      layers: layerPaths,
      config: manifest['config']?['digest'] as String?,
    );
    onProgress('Imagen $image descargada correctamente');
    return true;
  }

  /// Crea y ejecuta un contenedor a partir de [image]; retorna su ID o `null`.
  Future<String?> run(
    String image,
    List<String> cmd, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    if (!_checkInit('run')) return null;
    final img = _images[image];
    if (img == null) {
      onErr?.call(
        'Imagen "$image" no encontrada. Usa "docker pull $image" primero.',
      );
      return null;
    }

    final id = _store.generateId();
    final containerDir = '$_containersDir/$id';
    final rootfs = '$containerDir/rootfs';
    Directory(rootfs).createSync(recursive: true);

    if (!await _store.extractLayers(img.layers, rootfs, onErr)) {
      _store.deleteDirSafe(containerDir);
      return null;
    }

    final entrypoint = cmd.isNotEmpty ? cmd : ['/bin/sh'];
    final container = DockerContainer(
      id: id,
      image: image,
      rootfs: rootfs,
      cmd: entrypoint,
      created: DateTime.now(),
    );
    _containers[id] = container;

    final exitCode = await _proot.exec(
      rootfs: rootfs,
      command: entrypoint.first,
      args: entrypoint.sublist(1),
      onOut: (l) {
        container.output.add(l);
        onOut?.call(l);
      },
      onErr: (l) {
        container.output.add('[stderr] $l');
        onErr?.call(l);
      },
      tag: 'docker:$id',
    );

    if (container.status == 'stopped') {
      log('Contenedor $id detenido por docker stop');
      return id;
    }
    container.exitCode = exitCode;
    container.status = exitCode == 0 ? 'exited' : 'error';
    log('Contenedor $id terminó con código $exitCode');
    return id;
  }

  List<Map<String, dynamic>> ps() =>
      _containers.values.map((c) => c.toSummaryMap()).toList();

  List<Map<String, dynamic>> images() => _images.entries
      .map((e) => {'name': e.key, 'layers': e.value.layers.length})
      .toList();

  /// Detiene si está activo y elimina el contenedor [id] junto con su carpeta.
  bool rm(String id) {
    if (!_containers.containsKey(id)) return false;
    stop(id);
    final c = _containers.remove(id)!;
    _store.deleteDirSafe(Directory(c.rootfs).parent.path);
    return true;
  }

  /// Detiene el proceso `proot` asociado al contenedor [id] (SIGTERM -> SIGKILL).
  bool stop(String id) {
    final c = _containers[id];
    if (c == null) return false;
    if (c.status != 'stopped') {
      final killed = _proot.killByTag('docker:$id');
      if (killed) {
        log('Contenedor $id: proceso proot detenido');
      } else if (c.status == 'running') {
        log('Contenedor $id: sin proceso activo, marcando como detenido');
      }
    }
    c.status = 'stopped';
    return true;
  }

  void dispose() => _registry.close();

  void log(String msg) => onLog?.call(msg);
}
