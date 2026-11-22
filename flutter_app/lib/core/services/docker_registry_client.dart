import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

import 'docker_models.dart';
import 'sha256_file.dart';

/// Cliente HTTP para Docker Hub Registry API v2 (linux/arm64).
///
/// Separa la autenticación, resolución de manifiestos multi-arch y descarga
/// verificada de capas SHA256 respecto al ciclo de vida de contenedores.
class DockerRegistryClient {
  static const _registryAuth = 'https://auth.docker.io/token';
  static const _registry = 'https://registry-1.docker.io';

  final http.Client _http;
  final void Function(String msg) _log;

  /// Crea el cliente con [httpClient] opcional (inyectable) y callback de log.
  DockerRegistryClient({
    http.Client? httpClient,
    required void Function(String msg) log,
  })  : _http = httpClient ?? http.Client(),
        _log = log;

  /// Solicita un token Bearer de solo lectura (`pull`) para `library/<repo>`.
  Future<String?> getAuthToken(String repo) async {
    try {
      final url =
          '$_registryAuth?service=registry.docker.io&scope=repository:library/$repo:pull';
      final r = await _http.get(Uri.parse(url));
      if (r.statusCode == 200) {
        return (jsonDecode(r.body) as Map)['token'] as String?;
      }
    } catch (e) {
      _log('Auth error: $e');
    }
    return null;
  }

  /// Obtiene el manifiesto de imagen para `linux/arm64` (soporta manifest list).
  Future<Map<String, dynamic>?> getArm64Manifest(
    DockerImageRef ref,
    String token,
  ) async {
    try {
      final url = '$_registry/v2/library/${ref.name}/manifests/${ref.tag}';
      final headers = {
        'Authorization': 'Bearer $token',
        'Accept':
            'application/vnd.docker.distribution.manifest.list.v2+json, '
            'application/vnd.docker.distribution.manifest.v2+json, '
            'application/vnd.oci.image.index.v1+json, '
            'application/vnd.oci.image.manifest.v1+json',
      };
      final r = await _http.get(Uri.parse(url), headers: headers);
      if (r.statusCode != 200) {
        _log('Manifest error: HTTP ${r.statusCode}');
        return null;
      }

      final raw = jsonDecode(r.body) as Map<String, dynamic>;
      final mediaType = raw['mediaType'] as String? ?? '';
      if (!mediaType.contains('manifest.list') &&
          !mediaType.contains('index') &&
          !raw.containsKey('manifests')) {
        return raw;
      }

      return _resolveArm64FromList(ref, token, raw['manifests'] as List? ?? []);
    } catch (e) {
      _log('Manifest error: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> _resolveArm64FromList(
    DockerImageRef ref,
    String token,
    List<dynamic> manifests,
  ) async {
    _log('Manifest list con ${manifests.length} arquitecturas');
    String? armDigest;
    for (final m in manifests) {
      final platform = m['platform'] as Map<String, dynamic>? ?? {};
      final arch = platform['architecture'] as String? ?? '';
      final os = platform['os'] as String? ?? '';
      if (os == 'linux' && (arch == 'arm64' || arch == 'aarch64')) {
        armDigest = m['digest'] as String?;
        _log('  Seleccionada: $os/$arch');
        break;
      }
    }
    if (armDigest == null) {
      _log('Error: no hay variante ARM64 para esta imagen');
      return null;
    }

    final armUrl = '$_registry/v2/library/${ref.name}/manifests/$armDigest';
    final armR = await _http.get(
      Uri.parse(armUrl),
      headers: {
        'Authorization': 'Bearer $token',
        'Accept':
            'application/vnd.docker.distribution.manifest.v2+json, '
            'application/vnd.oci.image.manifest.v1+json',
      },
    );
    if (armR.statusCode != 200) {
      _log('ARM64 manifest error: HTTP ${armR.statusCode}');
      return null;
    }
    return jsonDecode(armR.body) as Map<String, dynamic>;
  }

  /// Descarga una capa al caché `_layers/<digest>.blob` verificando SHA256.
  /// Si ya existe en caché y su hash coincide, evita re-descargarla.
  Future<String?> downloadLayer({
    required String containersDir,
    required String repo,
    required String digest,
    required String token,
    required void Function(int pct) onProgress,
  }) async {
    final safeDigest = digest.replaceAll(':', '_');
    final destPath = '$containersDir/_layers/$safeDigest.blob';
    final dest = File(destPath);

    if (digest.startsWith('sha256:') && dest.existsSync()) {
      final expected = digest.substring('sha256:'.length).toLowerCase();
      if (await sha256File(destPath) == expected) {
        _log('  Capa en caché verificada: $safeDigest');
        onProgress(100);
        return destPath;
      }
    }

    IOSink? output;
    try {
      final url = '$_registry/v2/library/$repo/blobs/$digest';
      final request = http.Request('GET', Uri.parse(url));
      request.headers['Authorization'] = 'Bearer $token';
      final response = await _http.send(request);
      if (response.statusCode != 200) {
        _log('Layer error: HTTP ${response.statusCode}');
        return null;
      }

      dest.parent.createSync(recursive: true);
      final total = response.contentLength ?? 0;
      var downloaded = 0;
      output = dest.openWrite();
      await for (final chunk in response.stream) {
        output.add(chunk);
        downloaded += chunk.length;
        if (total > 0) {
          final pct = downloaded * 100 ~/ total;
          if (pct % 20 == 0) onProgress(pct);
        }
      }
      await output.flush();
      await output.close();
      output = null;
      onProgress(100);

      if (digest.startsWith('sha256:')) {
        final expectedHash = digest.substring('sha256:'.length).toLowerCase();
        final actualHash = await sha256File(destPath);
        if (actualHash != expectedHash) {
          _log('Layer integridad SHA256 FALLIDA: $actualHash != $expectedHash');
          try {
            dest.deleteSync();
          } catch (_) {}
          return null;
        }
        _log('  Capa verificada: $safeDigest');
      }
      return destPath;
    } catch (e) {
      _log('Layer error: $e');
      return null;
    } finally {
      await output?.close();
    }
  }

  /// Libera el cliente HTTP subyacente.
  void close() => _http.close();
}
