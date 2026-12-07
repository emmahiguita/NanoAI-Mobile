// browser_http_download.dart — Orquestador de descargas HTTP rápidas y seguras en Nano.
//
// QUÉ HACE:
// Descarga archivos web validando políticas anti-SSRF, redirecciones HTTPS y cookies del
// origen, activando automáticamente rangos paralelos (2–4 flujos) en archivos >= 2 MiB.
//
// CÓMO FUNCIONA:
// Configura un `HttpClient` con 6 conexiones por host y delega transporte/cookies a
// [BrowserHttpDownloadTransport] y rangos concurrentes a [BrowserHttpParallelTransfer].
//
// POR QUÉ EXISTE:
// Maximiza la velocidad de descarga por internet conservando seguridad estricta (< 199 líneas).
library;

import 'dart:io' as io;

import 'browser_http_download_transport.dart';
import 'browser_http_parallel_transfer.dart';

/// Descarga un archivo HTTP a disco con la misma política de destinos del navegador.
abstract final class BrowserHttpDownload {
  static const _timeout = Duration(seconds: 30);
  static const _redirects = {301, 302, 303, 307, 308};

  /// Valida cada salto y usa transferencia paralela multi-rango si el servidor la soporta.
  static Future<io.File> save({
    required Uri uri,
    required Uri? page,
    required io.Directory directory,
    required String name,
    required bool Function(Uri) allows,
    required bool Function() isAlive,
    required bool useBrowserCookies,
    String? userAgent,
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    final client = io.HttpClient()
      ..connectionTimeout = _timeout
      ..idleTimeout = const Duration(seconds: 15)
      ..maxConnectionsPerHost = 6;
    client.findProxy = (_) => 'DIRECT';
    client.connectionFactory =
        (u, _, _) => BrowserHttpDownloadTransport.connectPinned(u, _timeout);
    try {
      var target = uri;
      for (var count = 0; count <= 5; ++count) {
        if (!isAlive()) throw StateError('La pestaña se cerró.');
        if (!_isHttp(target) || target.userInfo.isNotEmpty || !allows(target)) {
          throw const io.HttpException(
            'El destino de la descarga está bloqueado.',
          );
        }
        final cookies = (useBrowserCookies &&
                page != null &&
                _isHttp(page) &&
                page.origin == target.origin)
            ? await BrowserHttpDownloadTransport.collectSiteCookies(target, _timeout)
            : const <io.Cookie>[];
        final response = await BrowserHttpDownloadTransport.openGet(
          client: client,
          target: target,
          timeout: _timeout,
          userAgent: userAgent,
          cookies: cookies,
          isAlive: isAlive,
        );
        if (_redirects.contains(response.statusCode)) {
          final location = response.headers.value(io.HttpHeaders.locationHeader);
          if (location == null) break;
          final next = target.resolve(location);
          if (target.scheme == 'https' && next.scheme != 'https') {
            throw const io.HttpException(
              'El servidor intentó cambiar a una conexión insegura.',
            );
          }
          await response.listen((_) {}).cancel();
          target = next;
          continue;
        }
        if (response.statusCode != 200) {
          throw io.HttpException(
            'El servidor respondió HTTP ${response.statusCode}.',
          );
        }
        return await _transferValidatedResponse(
          client: client,
          target: target,
          response: response,
          directory: directory,
          name: name,
          userAgent: userAgent,
          cookies: cookies,
          isAlive: isAlive,
          onProgress: onProgress,
        );
      }
      throw const io.HttpException(
        'El servidor devolvió demasiadas redirecciones.',
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Activa ruta paralela (`Accept-Ranges: bytes` y >= 2 MiB) con respaldo secuencial limpio.
  static Future<io.File> _transferValidatedResponse({
    required io.HttpClient client,
    required Uri target,
    required io.HttpClientResponse response,
    required io.Directory directory,
    required String name,
    required String? userAgent,
    required List<io.Cookie> cookies,
    required bool Function() isAlive,
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    final file = io.File('${directory.path}/$name');
    final expected = response.contentLength;
    final acceptRanges =
        (response.headers.value(io.HttpHeaders.acceptRangesHeader) ?? '')
            .toLowerCase();
    final canParallel =
        expected >= BrowserHttpParallelTransfer.parallelThresholdBytes &&
            acceptRanges.contains('bytes') &&
            response.compressionState !=
                io.HttpClientResponseCompressionState.decompressed;

    if (canParallel) {
      try {
        await BrowserHttpParallelTransfer.downloadParallel(
          initialResponse: response,
          file: file,
          totalBytes: expected,
          timeout: _timeout,
          isAlive: isAlive,
          onProgress: onProgress,
          openRange: (start, end) => BrowserHttpDownloadTransport.openGet(
            client: client,
            target: target,
            timeout: _timeout,
            userAgent: userAgent,
            cookies: cookies,
            isAlive: isAlive,
            rangeHeader: 'bytes=$start-$end',
          ),
        );
        return file;
      } on ParallelRangeFallbackException {
        if (file.existsSync()) file.deleteSync();
        final fallback = await BrowserHttpDownloadTransport.openGet(
          client: client,
          target: target,
          timeout: _timeout,
          userAgent: userAgent,
          cookies: cookies,
          isAlive: isAlive,
        );
        if (fallback.statusCode != 200) {
          throw io.HttpException(
            'El servidor respondió HTTP ${fallback.statusCode}.',
          );
        }
        return _finishSingle(fallback, file, isAlive, onProgress);
      }
    }
    return _finishSingle(response, file, isAlive, onProgress);
  }

  static Future<io.File> _finishSingle(
    io.HttpClientResponse response,
    io.File file,
    bool Function() isAlive,
    void Function(int receivedBytes, int totalBytes)? onProgress,
  ) async {
    final written = await BrowserHttpDownloadTransport.writeSingleStream(
      response: response,
      file: file,
      timeout: _timeout,
      isAlive: isAlive,
      onProgress: onProgress,
    );
    final expected = response.contentLength;
    if (!isAlive()) throw StateError('La pestaña se cerró.');
    if (written == 0 ||
        (expected >= 0 &&
            response.compressionState !=
                io.HttpClientResponseCompressionState.decompressed &&
            expected != written)) {
      throw const io.HttpException('La transferencia terminó incompleta.');
    }
    return file;
  }

  static bool _isHttp(Uri uri) => uri.scheme == 'https' || uri.scheme == 'http';
}
