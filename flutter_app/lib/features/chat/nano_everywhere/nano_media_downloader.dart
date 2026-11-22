import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'nano_ai_models.dart';
import 'nano_media_format.dart';
part 'nano_media_download_transfer.dart';

/// Guarda recursos en Android mediante el sistema y conserva el destino inyectado.
class NanoMediaDownloader {
  NanoMediaDownloader({
    http.Client? client,
    String? basePath,
    MethodChannel? channel,
  }) : _ownsClient = client == null,
       _client = client ?? http.Client(),
       _basePath = basePath ?? '${Directory.systemTemp.path}/NanoAI',
       _preferNative =
           basePath == null && (channel != null || Platform.isAndroid),
       _channel = channel ?? const MethodChannel('dev.nanoai/floating');

  final http.Client _client;
  final bool _ownsClient;
  final bool _preferNative;
  final String _basePath;
  final MethodChannel _channel;
  final _operations = <_NanoDownloadOperation>{};
  static int _nextToken = 0;
  bool _disposed = false;

  /// Detiene transferencias y evita iniciar otro archivo de un lote cancelado.
  void cancelActive() {
    for (final operation in _operations) {
      operation.cancel();
    }
  }

  /// Solo cierra el cliente construido aquí; el cliente inyectado tiene dueño.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    cancelActive();
    if (_ownsClient) _client.close();
  }

  /// Registra cada operación para cancelarla sin cerrar clientes compartidos.
  _NanoDownloadOperation _beginOperation() {
    if (_disposed) throw StateError('El descargador está cerrado.');
    final operation = _NanoDownloadOperation();
    _operations.add(operation);
    return operation;
  }

  /// Guarda el recurso en su categoría y devuelve el destino confirmado.
  Future<File> download(
    NanoMediaResource resource, {
    void Function(double progress)? onProgress,
  }) async {
    final operation = _beginOperation();
    try {
      return await _download(resource, operation, onProgress: onProgress);
    } finally {
      _operations.remove(operation);
    }
  }

  /// Comparte cancelación con el lote y no reintenta una petición nativa enviada.
  Future<File> _download(
    NanoMediaResource resource,
    _NanoDownloadOperation operation, {
    void Function(double progress)? onProgress,
  }) async {
    operation.check();
    final uri = Uri.tryParse(resource.url);
    if (uri == null || !NanoMediaFormat.isWebUri(uri)) {
      throw const FormatException('El archivo necesita un enlace HTTP válido.');
    }
    if (_preferNative) {
      final file = await _downloadNative(resource, operation);
      onProgress?.call(1);
      return file;
    }
    return _downloadHttp(resource, operation, onProgress);
  }

  /// El token cancela exclusivamente la descarga solicitada por este turno.
  Future<File> _downloadNative(
    NanoMediaResource resource,
    _NanoDownloadOperation operation,
  ) async {
    final token = '${DateTime.now().microsecondsSinceEpoch}-${++_nextToken}';
    try {
      final result = await operation.wait(
        _channel.invokeMapMethod<String, Object?>('downloadMedia', {
          'url': resource.url,
          'filename': _sanitizeFilename(resource),
          'category': resource.type.name,
          'resolved': true,
          'token': token,
        }),
      );
      operation.check();
      final path = result?['path'];
      if (result?['ok'] != true || path is! String || path.isEmpty) {
        throw StateError('Android no confirmó que se guardara el archivo.');
      }
      return File(path);
    } on _NanoDownloadCancelled {
      try {
        await _channel.invokeMethod<bool>('cancelMediaDownload', {
          'token': token,
        });
      } on PlatformException {
        // El resultado queda sin confirmar cuando falla el puente al cancelar.
      }
      rethrow;
    }
  }

  /// Ejecuta un lote secuencial; cancelar impide despachar los archivos restantes.
  Future<List<File>> downloadBatch(
    List<NanoMediaResource> items, {
    void Function(int current, int total)? onProgressItem,
  }) async {
    final operation = _beginOperation();
    final results = <File>[];
    try {
      for (int i = 0; i < items.length && !operation.cancelled; i++) {
        onProgressItem?.call(i + 1, items.length);
        try {
          final file = await _download(items[i], operation);
          operation.check();
          results.add(file);
        } catch (_) {
          if (operation.cancelled) break;
          // Un fallo individual no reintenta el mismo recurso.
        }
      }
      return results;
    } finally {
      _operations.remove(operation);
    }
  }

  /// Conserva nombres válidos y la extensión resuelta por el tipo del recurso.
  String _sanitizeFilename(NanoMediaResource resource) {
    var name = resource.title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    if (name.isEmpty || name.length > 50) {
      name = 'nano_${DateTime.now().millisecondsSinceEpoch}';
    }
    final ext = NanoMediaFormat.extensionFor(resource);
    if (!name.toLowerCase().endsWith('.$ext')) {
      name = '$name.$ext';
    }
    return name;
  }
}
