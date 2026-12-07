// mnn_omni_manifest.part.dart — Modelo de artefacto y consulta de árbol Hugging Face para MnnOmniPackage.
// QUÉ HACE: Define [MnnArtifact] y valida el manifiesto remoto de la revisión fija en Hugging Face.
// CÓMO FUNCIONA: Consulta la API `/api/models/.../tree/...` y verifica hashes SHA-256 (LFS) y SHA-1 (Git).
// POR QUÉ EXISTE: Separa la resolución del manifiesto de la instalación transaccional (< 200 líneas).
part of 'mnn_omni_package.dart';

/// Descriptor inmutable de un archivo requerido dentro del paquete multimodal MNN.
class MnnArtifact {
  final String path, oid;
  final int size;
  final bool isLfs;
  const MnnArtifact(this.path, this.oid, this.size, this.isLfs);
}

/// Descarga y valida la lista oficial de artefactos de la revisión inmutable de MNN.
Future<List<MnnArtifact>> _fetchMnnManifest(http.Client client) async {
  final treeUri = Uri.https(
    'huggingface.co',
    '/api/models/${MnnOmniPackage.repo}/tree/${MnnOmniPackage.revision}',
    {'recursive': 'true', 'expand': 'true'},
  );
  final response = await client
      .get(treeUri)
      .timeout(const Duration(seconds: 30));
  if (response.statusCode != 200) {
    throw DownloadException(
      'No se pudo leer la revisión MNN (HTTP ${response.statusCode}).',
    );
  }
  final rows = (jsonDecode(response.body) as List)
      .whereType<Map<String, dynamic>>();
  final found = <String, MnnArtifact>{};
  for (final row in rows) {
    final path = row['path'] as String?;
    if (path == null || !MnnOmniPackage.requiredFiles.contains(path)) continue;
    final lfs = row['lfs'];
    final oidText = lfs is Map
        ? lfs['oid']?.toString()
        : row['oid']?.toString();
    final oid = oidText?.replaceFirst('sha256:', '');
    final size = lfs is Map ? lfs['size'] : row['size'];
    final isLfs = lfs is Map;
    final validHash =
        oid != null &&
        RegExp(
          isLfs ? r'^[0-9a-fA-F]{64}$' : r'^[0-9a-fA-F]{40}$',
        ).hasMatch(oid);
    if (!validHash || size is! int || size <= 0) {
      throw DownloadException(
        'Metadatos de integridad incompletos para $path.',
      );
    }
    found[path] = MnnArtifact(path, oid, size, isLfs);
  }
  if (found.keys.toSet().length != MnnOmniPackage.requiredFiles.length) {
    throw DownloadException(
      'La revisión oficial no contiene el paquete multimedia completo.',
    );
  }
  return [for (final name in MnnOmniPackage.requiredFiles) found[name]!];
}
