// model_downloader_hash.part.dart — Funciones criptográficas y lectura de cabeceras HTTP para ModelDownloader.
// QUÉ HACE: Calcula hashes SHA-256 (LFS) y Git blob SHA-1 en streaming y extrae Content-Range.
// CÓMO FUNCIONA: Procesa el archivo por bloques sin cargarlo completo en memoria RAM.
// POR QUÉ EXISTE: Aísla la verificación de integridad del motor de descarga HTTP (< 200 líneas).
part of 'model_downloader.dart';

/// Calcula el hash SHA-256 de [file] en streaming.
Future<String> _sha256Of(File file) async {
  final digest = await crypto.sha256.bind(file.openRead()).first;
  return digest.toString();
}

/// Verifica archivos pequeños no-LFS contra el Git blob SHA-1 del commit fijado.
Future<String> _gitBlobSha1Of(File file) async {
  final length = await file.length();
  final header = utf8.encode('blob $length\u0000');
  Stream<List<int>> combinedStream() async* {
    yield header;
    yield* file.openRead();
  }
  final digest = await crypto.sha1.bind(combinedStream()).first;
  return digest.toString();
}

/// Extrae el tamaño total en bytes desde la cabecera HTTP `Content-Range` (206 Partial Content).
int? _contentRangeTotal(http.StreamedResponse response) {
  final value = response.headers[HttpHeaders.contentRangeHeader];
  if (value == null) return null;
  final slash = value.lastIndexOf('/');
  if (slash < 0 || slash == value.length - 1) return null;
  return int.tryParse(value.substring(slash + 1));
}

/// Excepción controlada para errores de red, truncamiento, cancelación o fallo de checksum.
class DownloadException implements Exception {
  final String message;
  DownloadException(this.message);

  factory DownloadException.hashMismatch(String actual, String expected) =>
      DownloadException(
        'SHA256 no coincide: esperado $expected, recibido $actual',
      );

  factory DownloadException.cancelled() =>
      DownloadException('descarga cancelada');

  @override
  String toString() => 'DownloadException: $message';
}
