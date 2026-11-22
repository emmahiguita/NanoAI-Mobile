import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

/// Resultado de verificación previa de descarga (MIME, tamaño y SHA-256).
final class BrowserDownloadMetadata {
  const BrowserDownloadMetadata({
    required this.mimeType,
    required this.sizeBytes,
    this.sha256Hex,
  });

  final String mimeType;
  final int sizeBytes;
  final String? sha256Hex;
}

/// Inspecciona cabeceras y hash SHA-256 (hasta 8 MB) sin ejecutar el archivo.
abstract final class BrowserDownloadVerifier {
  static const int maxHashBytes = 8 * 1024 * 1024;

  static Future<BrowserDownloadMetadata?> inspect(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') return null;
    final client = http.Client();
    try {
      final head = await client
          .head(uri)
          .timeout(const Duration(seconds: 6));
      final mime = (head.headers['content-type'] ?? 'application/octet-stream')
          .split(';')
          .first
          .trim();
      final length = int.tryParse(head.headers['content-length'] ?? '') ?? 0;
      if (length > 0 && length <= maxHashBytes) {
        final res = await client
            .get(uri)
            .timeout(const Duration(seconds: 10));
        if (res.statusCode >= 200 && res.statusCode < 300) {
          final hash = sha256.convert(res.bodyBytes).toString();
          return BrowserDownloadMetadata(
            mimeType: mime,
            sizeBytes: res.bodyBytes.length,
            sha256Hex: hash,
          );
        }
      }
      return BrowserDownloadMetadata(mimeType: mime, sizeBytes: length);
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  static String formatSummary(String url, BrowserDownloadMetadata? meta) {
    if (meta == null) return 'Descarga autorizada: $url';
    final sha = meta.sha256Hex == null ? '' : ' · sha256:${meta.sha256Hex!.substring(0, 12)}';
    return 'Descarga verificada (${meta.mimeType}, ${meta.sizeBytes} bytes$sha): $url';
  }
}
