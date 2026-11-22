/// Referencia parseada de una imagen Docker (`name:tag`).
class DockerImageRef {
  final String name;
  final String tag;

  const DockerImageRef({required this.name, required this.tag});

  /// Parsea `"alpine"` o `"alpine:3.19"` asignando `"latest"` por defecto.
  factory DockerImageRef.parse(String image) {
    final idx = image.indexOf(':');
    if (idx < 0) return DockerImageRef(name: image, tag: 'latest');
    return DockerImageRef(
      name: image.substring(0, idx),
      tag: image.substring(idx + 1),
    );
  }
}

/// Metadatos locales de una imagen descargada (capas en disco y config digest).
class DockerImage {
  final String name;
  final String tag;
  final List<String> layers;
  final String? config;

  const DockerImage({
    required this.name,
    required this.tag,
    required this.layers,
    this.config,
  });
}

/// Estado en memoria de un contenedor gestionado por [DockerManager].
class DockerContainer {
  final String id;
  final String image;
  final String rootfs;
  final List<String> cmd;
  final DateTime created;
  String status = 'running';
  int? exitCode;
  final List<String> output = [];

  DockerContainer({
    required this.id,
    required this.image,
    required this.rootfs,
    required this.cmd,
    required this.created,
  });

  /// Serializa un resumen seguro para `docker ps` (sin RangeError en IDs cortos).
  Map<String, dynamic> toSummaryMap() {
    final shortId = id.length > 12 ? id.substring(0, 12) : id;
    final createdStr = created.toString();
    final shortCreated =
        createdStr.length >= 19 ? createdStr.substring(0, 19) : createdStr;
    return {
      'id': shortId,
      'image': image,
      'status': status,
      'created': shortCreated,
      'exitCode': exitCode,
    };
  }
}
