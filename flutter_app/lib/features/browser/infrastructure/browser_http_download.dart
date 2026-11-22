import 'dart:io' as io;

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'browser_security_firewall.dart';

/// Descarga un archivo HTTP a disco con la misma política de destinos del navegador.
abstract final class BrowserHttpDownload {
  static const _timeout = Duration(seconds: 30);
  static const _redirects = {301, 302, 303, 307, 308};

  /// Valida cada salto y limita la memoria al tamaño de los bloques de red.
  static Future<io.File> save({
    required Uri uri,
    required Uri? page,
    required io.Directory directory,
    required String name,
    required bool Function(Uri) allows,
    required bool Function() isAlive,
    required bool useBrowserCookies,
    String? userAgent,
  }) async {
    final client = io.HttpClient()..connectionTimeout = _timeout;
    client.findProxy = (_) => 'DIRECT';
    client.connectionFactory = (uri, _, _) => _connect(uri);
    try {
      var target = uri;
      for (var count = 0; count <= 5; ++count) {
        if (!isAlive()) throw StateError('La pestaña se cerró.');
        if (!_isHttp(target) || target.userInfo.isNotEmpty || !allows(target)) {
          throw const io.HttpException(
            'El destino de la descarga está bloqueado.',
          );
        }
        final request = await client.getUrl(target).timeout(_timeout);
        request.followRedirects = false;
        request.headers.set(io.HttpHeaders.acceptEncodingHeader, 'identity');
        if (userAgent != null && userAgent.isNotEmpty &&
            !userAgent.contains(RegExp(r'[\r\n]'))) {
          request.headers.set(io.HttpHeaders.userAgentHeader, userAgent);
        }
        if (useBrowserCookies &&
            page != null && _isHttp(page) && page.origin == target.origin) {
          await _addSiteCookies(request, target);
        }
        if (!isAlive()) throw StateError('La pestaña se cerró.');
        final response = await request.close().timeout(_timeout);
        if (_redirects.contains(response.statusCode)) {
          final location = response.headers.value(
            io.HttpHeaders.locationHeader,
          );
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
        final file = io.File('${directory.path}/$name');
        final output = file.openWrite();
        var written = 0;
        try {
          await output.addStream(
            response.timeout(_timeout).map((chunk) {
              if (!isAlive()) throw StateError('La pestaña se cerró.');
              written += chunk.length;
              return chunk;
            }),
          );
        } finally {
          await output.close();
        }
        final expected = response.contentLength;
        if (!isAlive()) throw StateError('La pestaña se cerró.');
        if (written == 0 ||
            (expected >= 0 &&
             response.compressionState != io.HttpClientResponseCompressionState.decompressed &&
             expected != written)) {
          throw const io.HttpException('La transferencia terminó incompleta.');
        }
        return file;
      }
      throw const io.HttpException(
        'El servidor devolvió demasiadas redirecciones.',
      );
    } finally {
      client.close(force: true);
    }
  }

  static bool _isHttp(Uri uri) => uri.scheme == 'https' || uri.scheme == 'http';

  /// Conecta a la IP validada para evitar cambios de DNS entre validación y conexión.
  static Future<io.ConnectionTask<io.Socket>> _connect(Uri uri) async {
    final addresses = await io.InternetAddress.lookup(
      uri.host,
    ).timeout(_timeout);
    final public = addresses.where((address) {
      final raw = address.rawAddress;
      final mapped =
          raw.length == 16 &&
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

    // La conexión personalizada debe negociar TLS usando el nombre original.
    var cancelled = false;
    final secure = tcp.socket.then((socket) async {
      if (cancelled) {
        socket.destroy();
        throw const io.SocketException('Conexión cancelada.');
      }
      final connected = await io.SecureSocket.secure(socket, host: uri.host);
      if (cancelled) connected.destroy();
      return connected;
    });
    return io.ConnectionTask.fromSocket<io.Socket>(secure, () {
      cancelled = true;
      tcp.cancel();
    });
  }

  /// WebKit devuelve cookies por sufijo; verifica origen, dominio, path y vigencia.
  static Future<void> _addSiteCookies(
    io.HttpClientRequest request,
    Uri uri,
  ) async {
    final cookies = await CookieManager.instance()
        .getCookies(url: WebUri.uri(uri))
        .timeout(_timeout);
    final path = uri.path.isEmpty ? '/' : uri.path;
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final cookie in cookies) {
      final domain = cookie.domain?.toLowerCase() ?? '';
      // Android ya filtra por URL y puede omitir metadatos en cookies de host.
      final hostMatches = domain.isEmpty
          ? io.Platform.isAndroid
          : domain.startsWith('.')
              ? uri.host == domain.substring(1) || uri.host.endsWith(domain)
              : uri.host == domain;
      final cookiePath = cookie.path ?? '/';
      final pathMatches =
          path == cookiePath ||
          path.startsWith(
            cookiePath.endsWith('/') ? cookiePath : '$cookiePath/',
          );
      if (!hostMatches ||
          !pathMatches ||
          (cookie.expiresDate ?? now + 1) <= now ||
          (cookie.isSecure == true && uri.scheme != 'https')) {
        continue;
      }
      request.cookies.add(io.Cookie(cookie.name, cookie.value.toString()));
    }
  }
}
