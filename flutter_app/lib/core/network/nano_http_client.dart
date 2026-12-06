// nano_http_client.dart — Pool HTTP compartido y reciclaje limpio al cambiar de red.
//
// QUÉ HACE:
// Provee un `http.Client` respaldado por un `HttpClient` persistente (`maxConnectionsPerHost = 6`,
// `idleTimeout = 30s`) para reutilizar handshakes TCP/TLS en toda la app vía `http.runWithClient`.
//
// CÓMO FUNCIONA:
// Envuelve el `IOClient` compartido en `_PooledHttpClient` para que `close()` de cada servicio
// no destruya el pool global, y expone `reset()` para rotar sockets tras un cambio de red.
//
// POR QUÉ EXISTE:
// Reduce latencia de red en peticiones repetidas de IA, clima y APIs sin dependencias externas.
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

abstract final class NanoHttpClient {
  static HttpClient? _raw;
  static IOClient? _ioClient;

  static IOClient _ensurePool() {
    if (_ioClient != null) return _ioClient!;
    final raw = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12)
      ..idleTimeout = const Duration(seconds: 30)
      ..maxConnectionsPerHost = 6
      ..autoUncompress = true;
    _raw = raw;
    return _ioClient = IOClient(raw);
  }

  /// Fábrica para `http.runWithClient`: devuelve un cliente que preserva el pool al cerrarse.
  static http.Client create() => _PooledHttpClient(_ensurePool);

  /// Cierra sockets inactivos previos tras reconexión Wi-Fi/celular para evitar timeouts muertos.
  static void reset() {
    final prev = _raw;
    _raw = null;
    _ioClient = null;
    prev?.close(force: false);
  }
}

final class _PooledHttpClient extends http.BaseClient {
  _PooledHttpClient(this._provider);
  final IOClient Function() _provider;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) => _provider().send(request);

  @override
  void close() {
    // Mantiene vivo el pool compartido entre llamadas independientes.
  }
}
