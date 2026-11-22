import '../../browser/infrastructure/browser_security_firewall.dart';
import 'nano_ai_models.dart';

/// Mantiene el formato real al detectar y guardar el mismo recurso.
abstract final class NanoMediaFormat {
  static const _types = {
    NanoMediaType.video: {
      'mp4',
      'webm',
      'mov',
      'm4v',
      'mkv',
      'avi',
      'mpeg',
      '3gp',
    },
    NanoMediaType.image: {'jpg', 'jpeg', 'png', 'webp', 'gif', 'avif'},
    NanoMediaType.audio: {'mp3', 'm4a', 'wav', 'ogg', 'aac', 'flac'},
    NanoMediaType.document: {'pdf', 'doc', 'docx'},
  };

  static const _extensions = {
    'video/mp4': 'mp4',
    'video/webm': 'webm',
    'video/quicktime': 'mov',
    'video/x-matroska': 'mkv',
    'video/x-msvideo': 'avi',
    'video/x-m4v': 'm4v',
    'video/mpeg': 'mpeg',
    'video/3gpp': '3gp',
    'image/jpeg': 'jpg',
    'image/png': 'png',
    'image/webp': 'webp',
    'image/gif': 'gif',
    'image/avif': 'avif',
    'audio/mpeg': 'mp3',
    'audio/mp4': 'm4a',
    'audio/x-m4a': 'm4a',
    'audio/wav': 'wav',
    'audio/x-wav': 'wav',
    'audio/ogg': 'ogg',
    'audio/aac': 'aac',
    'audio/flac': 'flac',
    'application/pdf': 'pdf',
    'application/msword': 'doc',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document':
        'docx',
  };

  /// Aplica los límites de red de Nano a enlaces, redirecciones y fuentes HTML.
  static bool isWebUri(Uri uri) =>
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty &&
      BrowserSecurityFirewall.evaluateUri(uri).isAllowed;

  /// Elimina parámetros de la cabecera antes de comparar el tipo.
  static String mime(String? header) =>
      (header ?? '').split(';').first.trim().toLowerCase();

  /// Usa la extensión como evidencia secundaria solo para tipos genéricos.
  static NanoMediaType? detect(Uri uri, String mime) {
    final extension = switch (mime) {
      '' ||
      'application/octet-stream' ||
      'binary/octet-stream' => pathExtension(uri),
      _ => _extensions[mime],
    };
    for (final entry in _types.entries) {
      if (entry.value.contains(extension)) return entry.key;
    }
    return null;
  }

  /// Prefiere el formato anunciado por el servidor al nombre del enlace.
  static String extensionFor(NanoMediaResource resource) {
    final known = _extensions[resource.mimeType];
    final allowed = _types[resource.type]!;
    final uri = Uri.tryParse(resource.url);
    final suffix = uri == null ? null : pathExtension(uri);
    if (allowed.contains(known)) return known!;
    return allowed.contains(suffix) ? suffix! : allowed.first;
  }

  /// La consulta y el fragmento no forman parte del nombre del archivo.
  static String? pathExtension(Uri uri) {
    final name = uri.pathSegments.lastOrNull;
    final dot = name?.lastIndexOf('.') ?? -1;
    return dot > 0 ? name!.substring(dot + 1).toLowerCase() : null;
  }

  /// Genera miniatura si la URL corresponde a un servicio con CDN de vistas previas.
  static String? thumbnailForUri(Uri uri) {
    final host = uri.host.toLowerCase();
    if (host.contains('youtube.com') || host.contains('youtu.be')) {
      String? id;
      if (host.contains('youtu.be')) {
        id = uri.pathSegments.firstOrNull;
      } else if (uri.pathSegments.contains('watch')) {
        id = uri.queryParameters['v'];
      } else if (uri.pathSegments.contains('shorts') || uri.pathSegments.contains('embed')) {
        final idx = uri.pathSegments.contains('shorts')
            ? uri.pathSegments.indexOf('shorts')
            : uri.pathSegments.indexOf('embed');
        if (idx + 1 < uri.pathSegments.length) id = uri.pathSegments[idx + 1];
      }
      if (id != null && id.isNotEmpty) {
        return 'https://img.youtube.com/vi/$id/mqdefault.jpg';
      }
    }
    return null;
  }
}
