// browser_http_download_transport.dart — Transporte seguro, cookies y escritura bufferizada.
//
// QUÉ HACE:
// Provee sockets TCP/TLS con IP pública fijada (anti-DNS-rebinding/SSRF), recolección
// validada de cookies del origen y escritura secuencial en bloques de 128 KiB.
//
// CÓMO FUNCIONA:
// Separa la capa de red/disco de bajo nivel de la orquestación de redirecciones y rangos
// paralelos en [BrowserHttpDownload] y [BrowserHttpParallelTransfer].
//
// POR QUÉ EXISTE:
// Mantiene cada módulo del motor de descargas estrictamente por debajo de 199 líneas (SRP).
library;

import 'dart:io' as io;
import 'dart:typed_data';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'browser_security_firewall.dart';

/// Utilidades de transporte seguro, cookies y escritura secuencial rápida para descargas.
abstract final class BrowserHttpDownloadTransport {
  static const int _singleFlushBytes = 128 * 1024; // 128 KiB

  /// Abre una solicitud HTTP GET configurando `Accept-Encoding: identity`, rango y cookies.
  static Future<io.HttpClientResponse> openGet({
    required io.HttpClient client,
    required Uri target,
    required Duration timeout,
    required String? userAgent,
    required List<io.Cookie> cookies,
    required bool Function() isAlive,
    String? rangeHeader,
  }) async {
    final request = await client.getUrl(target).timeout(timeout);
    request.followRedirects = false;
    request.headers.set(io.HttpHeaders.acceptEncodingHeader, 'identity');
    if (rangeHeader != null) {
      request.headers.set(io.HttpHeaders.rangeHeader, rangeHeader);
    }
    if (userAgent != null &&
        userAgent.isNotEmpty &&
        !userAgent.contains(RegExp(r'[\r\n]'))) {
      request.headers.set(io.HttpHeaders.userAgentHeader, userAgent);
    }
    if (cookies.isNotEmpty) request.cookies.addAll(cookies);
    if (!isAlive()) throw StateError('La pestaña se cerró.');
    return request.close().timeout(timeout);
  }

  /// Escribe un flujo único en bloques de 128 KiB reduciendo syscalls de almacenamiento.
  static Future<int> writeSingleStream({
    required io.HttpClientResponse response,
    required io.File file,
    required Duration timeout,
    required bool Function() isAlive,
    void Function(int received, int total)? onProgress,
    int maxBytes = 512 * 1024 * 1024,
  }) async {
    final raf = await file.open(mode: io.FileMode.write);
    final builder = BytesBuilder(copy: false);
    final total = response.contentLength;
    if (total > maxBytes) {
      await raf.close();
      throw const io.HttpException('La descarga excede el tamaño máximo permitido.');
    }
    var written = 0;
    try {
      await for (final chunk in response.timeout(timeout)) {
        if (!isAlive()) throw StateError('La pestaña se cerró.');
        if (chunk.isEmpty) continue;
        if (written + builder.length + chunk.length > maxBytes) {
          throw const io.HttpException('La descarga excede el tamaño máximo permitido.');
        }
        builder.add(chunk);
        if (builder.length >= _singleFlushBytes) {
          final data = builder.takeBytes();
          await raf.writeFrom(data);
          written += data.length;
          onProgress?.call(written, total);
        }
      }
      if (builder.isNotEmpty) {
        final data = builder.takeBytes();
        await raf.writeFrom(data);
        written += data.length;
        onProgress?.call(written, total);
      }
      return written;
    } finally {
      await raf.close();
    }
  }

  /// Conecta a la IP pública validada para impedir DNS rebinding entre chequeo y descarga.
  static Future<io.ConnectionTask<io.Socket>> connectPinned(
    Uri uri,
    Duration timeout,
  ) async {
    final addresses = await io.InternetAddress.lookup(uri.host).timeout(timeout);
    final public = addresses.where((address) {
      final raw = address.rawAddress;
      final mapped = raw.length == 16 &&
          raw.take(10).every((byte) => byte == 0) &&
          raw[10] == 255 &&
          raw[11] == 255;
      final host = mapped ? raw.skip(12).join('.') : address.address;
      return !BrowserSecurityFirewall.isPrivateOrLoopbackHost(host) &&
          host != '::';
    });
    if (public.isEmpty) {
      throw const io.SocketException('Dirección de descarga bloqueada.');
    }
    final tcp = await io.Socket.startConnect(public.first, uri.port);
    if (uri.scheme == 'http') return tcp;
    var cancelled = false;
    final secure = tcp.socket.then((socket) async {
      if (cancelled) {
        socket.destroy();
        throw const io.SocketException('Conexión cancelada.');
      }
      final connected = await io.SecureSocket.secure(socket, host: uri.host);
      if (cancelled) {
        connected.destroy();
        throw const io.SocketException('Conexión cancelada.');
      }
      return connected;
    });
    return io.ConnectionTask.fromSocket<io.Socket>(secure, () {
      cancelled = true;
      tcp.cancel();
    });
  }

  /// Recolecta una sola vez las cookies válidas del origen para compartirlas entre tramos.
  static Future<List<io.Cookie>> collectSiteCookies(
    Uri uri,
    Duration timeout,
  ) async {
    final cookies = await CookieManager.instance()
        .getCookies(url: WebUri.uri(uri))
        .timeout(timeout);
    final path = uri.path.isEmpty ? '/' : uri.path;
    final now = DateTime.now().millisecondsSinceEpoch;
    final result = <io.Cookie>[];
    for (final cookie in cookies) {
      final domain = cookie.domain?.toLowerCase() ?? '';
      final hostMatches = domain.isEmpty
          ? io.Platform.isAndroid
          : domain.startsWith('.')
              ? uri.host == domain.substring(1) || uri.host.endsWith(domain)
              : uri.host == domain;
      final cookiePath = cookie.path ?? '/';
      final pathMatches = path == cookiePath ||
          path.startsWith(cookiePath.endsWith('/') ? cookiePath : '$cookiePath/');
      if (!hostMatches ||
          !pathMatches ||
          (cookie.expiresDate ?? now + 1) <= now ||
          (cookie.isSecure == true && uri.scheme != 'https')) {
        continue;
      }
      try {
        result.add(io.Cookie(cookie.name, cookie.value.toString()));
      } on FormatException {
        // Ignora cookies con caracteres no RFC6265 sin abortar la descarga.
        continue;
      }
    }
    return result;
  }
}
