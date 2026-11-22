/// Transporte HTTP seguro con soporte de `ExecutionBudget` y saneo de errores.
library;

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_provider_models.dart';
import 'execution_budget.dart';

/// Ejecuta peticiones POST JSON respetando timeouts de presupuesto y cancelación.
final class ApiProviderHttpClient {
  ApiProviderHttpClient({
    http.Client? client,
    this.requestTimeout = const Duration(seconds: 45),
  }) : _client = client;

  final http.Client? _client;
  final Duration requestTimeout;
  final Set<http.Client> _active = {};
  bool _closed = false;

  bool get isClosed => _closed;

  /// Cierra clientes HTTP en vuelo para abortar peticiones pendientes al salir.
  void close() {
    _closed = true;
    for (final client in _active.toList()) {
      client.close();
    }
    _active.clear();
  }

  /// Envía un POST JSON y decodifica el objeto de respuesta validando HTTP 2xx.
  Future<Map<String, dynamic>> postJson({
    required Uri uri,
    required Map<String, String> headers,
    required Map<String, dynamic> body,
    required ApiProviderKind provider,
  }) async {
    if (_closed) throw const ApiProviderException('Cliente API cerrado.');
    final client = _client ?? http.Client();
    _active.add(client);
    void Function()? detach;
    try {
      final budget = ExecutionBudget.current;
      detach = budget?.register(client.close);
      final remaining = budget?.remaining;
      final timeout = remaining != null && remaining < requestTimeout
          ? remaining
          : requestTimeout;
      final response = await client
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(timeout);
      budget?.check();

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiProviderException(
          _formatHttpError(provider, response.statusCode, decoded),
        );
      }
      if (decoded is! Map<String, dynamic>) {
        throw ApiProviderException(
          '${provider.label} devolvió una respuesta inválida.',
        );
      }
      return decoded;
    } on ApiProviderException {
      rethrow;
    } catch (error) {
      throw ApiProviderException(
        'No se pudo conectar con ${provider.label}: ${_safeNetworkError(error)}',
      );
    } finally {
      detach?.call();
      _active.remove(client);
      if (_client == null) client.close();
    }
  }

  /// Exige HTTPS estricto sin credenciales ni query en endpoints personalizados.
  static void validateCustomHttpsEndpoint(String baseUrl) {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const ApiProviderException(
        'El endpoint personalizado debe ser una URL HTTPS válida sin usuario, parámetros ni fragmento.',
      );
    }
  }

  static String trimTrailingSlash(String value) =>
      value.trim().replaceFirst(RegExp(r'/+$'), '');

  Object? _tryDecodeJson(String raw) {
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

  String _formatHttpError(
    ApiProviderKind provider,
    int statusCode,
    Object? decoded,
  ) {
    String? detail;
    if (decoded is Map) {
      final error = decoded['error'];
      if (error is Map && error['message'] is String) {
        detail = error['message'] as String;
      } else if (decoded['message'] is String) {
        detail = decoded['message'] as String;
      }
    }
    final clean = detail?.replaceAll(RegExp(r'\s+'), ' ').trim();
    final suffix = clean == null || clean.isEmpty
        ? ''
        : ': ${clean.substring(0, clean.length.clamp(0, 180).toInt())}';
    return '${provider.label} respondió HTTP $statusCode$suffix';
  }

  String _safeNetworkError(Object error) {
    final message = error.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    if (message.isEmpty) return 'revisa la conexión a Internet';
    return message.substring(0, message.length.clamp(0, 180).toInt());
  }
}
