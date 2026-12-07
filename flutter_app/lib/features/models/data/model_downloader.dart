// model_downloader.dart — Descargador HTTP reanudable con verificación SHA-256 / Git Blob SHA-1.
// QUÉ HACE: Descarga modelos hacia `.part` en streaming, soporta Range HTTP 206 y aborto inmediato.
// CÓMO FUNCIONA: Usa [http.AbortableRequest] y delega el cálculo de checksums a `model_downloader_hash.part.dart`.
// POR QUÉ EXISTE: Garantiza descargas atómicas sin corromper archivos ni saturar la RAM (< 200 líneas).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart' as crypto;
import 'package:http/http.dart' as http;

import 'model_integrity.dart';

part 'model_downloader_hash.part.dart';

/// Descargador de modelos GGUF/LiteRT/MNN con integridad criptográfica obligatoria.
class ModelDownloader {
  final http.Client _client;
  Completer<void>? _activeAbort;

  ModelDownloader({http.Client? client}) : _client = client ?? http.Client();

  /// Descarga [url] hacia [destPath] reportando progreso `0..1` y verificando su hash antes del rename.
  Future<File> download({
    required String url,
    required String destPath,
    String? expectedSha256,
    String? expectedGitBlobSha1,
    void Function(double progress)? onProgress,
    void Function()? onVerifying,
    Future<bool> Function()? cancelToken,
  }) async {
    final abort = Completer<void>();
    _activeAbort = abort;
    try {
      final dest = File(destPath);
      final part = File('$destPath.part');
      await dest.parent.create(recursive: true);

      var resumeFrom = 0;
      if (await part.exists()) resumeFrom = await part.length();

      final request = http.AbortableRequest(
        'GET',
        Uri.parse(url),
        abortTrigger: abort.future,
      );
      if (resumeFrom > 0) request.headers['Range'] = 'bytes=$resumeFrom-';
      final response = await _client.send(request);
      final status = response.statusCode;

      if (status == 200) {
        resumeFrom = 0;
        await _pump(
          response,
          part.openWrite(mode: FileMode.write),
          offset: 0,
          expectedLength: response.contentLength,
          progressTotalLength: response.contentLength,
          onProgress: onProgress,
          cancelToken: cancelToken,
        );
      } else if (status == 206 && resumeFrom > 0) {
        final totalLength =
            _contentRangeTotal(response) ??
            (response.contentLength == null
                ? null
                : resumeFrom + response.contentLength!);
        await _pump(
          response,
          part.openWrite(mode: FileMode.writeOnlyAppend),
          offset: resumeFrom,
          expectedLength: response.contentLength,
          progressTotalLength: totalLength,
          onProgress: onProgress,
          cancelToken: cancelToken,
        );
      } else if (status == 416 && resumeFrom > 0) {
        // Range más allá del final: el archivo .part ya está completo; se valida el hash abajo.
      } else {
        throw DownloadException('HTTP $status al descargar $url');
      }

      if (cancelToken != null && await cancelToken()) {
        throw DownloadException.cancelled();
      }
      onVerifying?.call();
      if ((expectedSha256 == null) == (expectedGitBlobSha1 == null)) {
        throw ArgumentError('Indica exactamente un hash SHA-256 o Git blob SHA-1.');
      }
      final matches = expectedSha256 != null
          ? (await _sha256Of(part)).toLowerCase() == expectedSha256.toLowerCase()
          : (await _gitBlobSha1Of(part)).toLowerCase() == expectedGitBlobSha1!.toLowerCase();
      if (!matches) {
        await part.delete();
        throw DownloadException('El checksum del archivo no coincide con la revisión fijada.');
      }

      if (await dest.exists()) await dest.delete();
      try {
        await part.rename(dest.path);
      } on FileSystemException catch (e) {
        throw DownloadException(
          'rename atómico falló para ${dest.path}: ${e.message}',
        );
      }
      if (expectedSha256 != null) {
        await ModelIntegrity.writeManifest(dest, expectedSha256);
      }
      return dest;
    } on http.RequestAbortedException {
      throw DownloadException.cancelled();
    } finally {
      if (identical(_activeAbort, abort)) _activeAbort = null;
    }
  }

  /// Vuelca el stream HTTP en disco verificando cancelación cooperativa y longitud esperada.
  Future<void> _pump(
    http.StreamedResponse response,
    IOSink sink, {
    required int offset,
    required int? expectedLength,
    required int? progressTotalLength,
    required void Function(double)? onProgress,
    required Future<bool> Function()? cancelToken,
  }) async {
    try {
      var written = 0;
      await for (final chunk in response.stream) {
        if (cancelToken != null && await cancelToken()) {
          throw DownloadException.cancelled();
        }
        sink.add(chunk);
        written += chunk.length;
        if (onProgress != null &&
            progressTotalLength != null &&
            progressTotalLength > 0) {
          onProgress(
            ((offset + written) / progressTotalLength).clamp(0.0, 1.0),
          );
        }
      }
      if (expectedLength != null && written != expectedLength) {
        throw DownloadException(
          'descarga truncada: $written de $expectedLength bytes',
        );
      }
    } finally {
      await sink.close();
    }
  }

  /// Aborta la petición/stream activo de inmediato; es idempotente.
  void cancel() {
    final abort = _activeAbort;
    if (abort != null && !abort.isCompleted) abort.complete();
  }

  /// Cancela cualquier descarga en vuelo y cierra el cliente HTTP subyacente.
  void dispose() {
    cancel();
    _client.close();
  }
}
