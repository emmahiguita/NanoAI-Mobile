part of 'nano_media_downloader.dart';

/// Señal por operación: aborta HTTP sin cerrar el cliente de otro propietario.
class _NanoDownloadOperation {
  final _abort = Completer<void>();
  bool get cancelled => _abort.isCompleted;

  /// La cancelación es idempotente y también despierta esperas nativas pendientes.
  void cancel() {
    if (!cancelled) _abort.complete();
  }

  /// Evita escribir, renombrar o iniciar otro recurso después de detener el lote.
  void check() {
    if (cancelled) throw const _NanoDownloadCancelled();
  }

  /// Descarta un resultado tardío; cancelar no revierte lo ya aceptado por Android.
  Future<T> wait<T>(Future<T> pending) => Future.any([
    pending,
    _abort.future.then<T>((_) => throw const _NanoDownloadCancelled()),
  ]);
}

/// Error interno que permite terminar el lote sin anunciar un éxito tardío.
class _NanoDownloadCancelled implements Exception {
  const _NanoDownloadCancelled();
}

/// Transferencia HTTP separada del despacho nativo y de la propiedad del cliente.
extension _NanoMediaDownloadTransfer on NanoMediaDownloader {
  /// Conserva el parcial al cancelar y cierra siempre el stream y el archivo.
  Future<File> _downloadHttp(
    NanoMediaResource resource,
    _NanoDownloadOperation operation,
    void Function(double progress)? onProgress,
  ) async {
    final subfolder = switch (resource.type) {
      NanoMediaType.video => 'Videos',
      NanoMediaType.image => 'Imagenes',
      NanoMediaType.audio => 'Audios',
      NanoMediaType.document => 'Documentos',
    };
    final directory = Directory(
      p.join(await resolveRootDirectory(), subfolder),
    );
    await directory.create(recursive: true);
    operation.check();
    final name = _sanitizeFilename(resource);
    final target = File(p.join(directory.path, name));
    final partial = File('${target.path}.part');
    var downloaded = await partial.exists() ? await partial.length() : 0;
    operation.check();
    final uri = Uri.parse(resource.url);
    final request = http.AbortableRequest(
      'GET',
      uri,
      abortTrigger: operation._abort.future,
    );
    request.headers['Accept-Encoding'] = 'identity';
    if (downloaded > 0) request.headers['Range'] = 'bytes=$downloaded-';
    final response = await operation.wait(_client.send(request));
    if (response.statusCode != 200 && response.statusCode != 206) {
      await response.stream.listen(null).cancel();
      throw HttpException('Error HTTP ${response.statusCode} al descargar.');
    }
    final mime = NanoMediaFormat.mime(response.headers['content-type']);
    final type = NanoMediaFormat.detect(uri, mime);
    if (type != resource.type) {
      await response.stream.listen(null).cancel();
      throw const HttpException(
        'El servidor devolvió un tipo de archivo distinto.',
      );
    }
    int? rangeTotal;
    if (response.statusCode == 206) {
      final range = RegExp(
        r'^bytes (\d+)-(\d+)/(\d+)$',
      ).firstMatch(response.headers['content-range'] ?? '');
      rangeTotal = int.tryParse(range?.group(3) ?? '');
      if (rangeTotal == null ||
          int.tryParse(range?.group(1) ?? '') != downloaded ||
          int.tryParse(range?.group(2) ?? '') != rangeTotal - 1) {
        await response.stream.listen(null).cancel();
        throw const HttpException(
          'El servidor devolvió un fragmento inesperado.',
        );
      }
    }
    if (response.statusCode == 200) downloaded = 0;
    final total = rangeTotal ?? response.contentLength;
    final sink = partial.openWrite(
      mode: response.statusCode == 206 ? FileMode.append : FileMode.write,
    );
    // Encadena la escritura al stream y limita las notificaciones de progreso.
    var lastProgressPercent = -1;
    try {
      await sink.addStream(response.stream.map((chunk) {
        operation.check();
        downloaded += chunk.length;
        if (total != null && total > 0 && onProgress != null) {
          final progress = downloaded / total;
          final percent = (progress * 100).floor().clamp(0, 100);
          if (percent != lastProgressPercent) {
            lastProgressPercent = percent;
            onProgress(progress.clamp(0.0, 1.0));
          }
        }
        return chunk;
      }));
    } finally {
      await sink.close();
    }
    operation.check();
    if (downloaded == 0 || (total != null && downloaded != total)) {
      throw const HttpException('La transferencia terminó incompleta.');
    }
    if (await target.exists()) await target.delete();
    operation.check();
    return partial.rename(target.path);
  }
}
