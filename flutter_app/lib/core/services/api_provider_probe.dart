import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api_provider_service.dart';

part 'api_provider_probe_diagnostics.dart';

/// Comprueba un borrador de API con un cliente propio y errores aptos para UI.
/// Reutiliza el generador de producción para la prueba de respuesta.
final class ApiProviderProbe {
  static const _timeout = Duration(seconds: 12);
  static const _maxCatalogBytes = 2 * 1024 * 1024;
  final _client = _ProbeHttpClient();

  /// Cierra la petición al abandonar el formulario.
  void close() => _client.close();

  /// Las APIs integradas solo reciben credenciales en su origen oficial.
  /// El destino configurable debe ser HTTPS y se muestra en el formulario.
  static Uri validateBase(ApiProviderConfig config) {
    final uri = Uri.tryParse(config.baseUrl.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const ApiProviderException('Escribe una URL base HTTPS válida.');
    }
    if (config.provider != ApiProviderKind.openAiCompatible &&
        uri.origin != Uri.parse(config.provider.defaultBaseUrl).origin) {
      throw const ApiProviderException('La URL no corresponde al proveedor.');
    }
    return uri;
  }

  /// Consulta el catálogo sin enviar texto de chat ni guardar el borrador.
  Future<List<String>> listModels(ApiProviderConfig config, String key) =>
      _observe(config.provider, 'catalog', key, () => _listModels(config, key));

  /// Envía un turno escrito por la persona en la conversación de prueba.
  Future<String> testResponse({
    required ApiProviderSettingsStore store,
    required ApiProviderConfig config,
    required String key,
    required String prompt,
    List<Map<String, String>> history = const [],
  }) => _observe(
    config.provider,
    'response',
    key,
    () => _generateTestResponse(store, config, key, prompt, history),
  );

  /// Usa la autenticación y el endpoint de catálogo del proveedor elegido.
  Future<List<String>> _listModels(ApiProviderConfig config, String key) async {
    final base = validateBase(
      config,
    ).toString().replaceFirst(RegExp(r'/+$'), '');
    final provider = config.provider;
    final headers = switch (provider) {
      ApiProviderKind.gemini => {'x-goog-api-key': key},
      ApiProviderKind.anthropic => {
        'x-api-key': key,
        'anthropic-version': '2023-06-01',
      },
      _ => {'Authorization': 'Bearer $key'},
    };
    try {
      if (provider == ApiProviderKind.openRouter) {
        // El catálogo de OpenRouter es público. /key sí comprueba la credencial.
        final credential = await _getJson(
          Uri.parse('$base/key'),
          headers,
        ).timeout(_timeout);
        if (credential['data'] is! Map) {
          throw const ApiProviderException(
            'El proveedor no confirmó la clave.',
          );
        }
      }
      final path = switch (provider) {
        ApiProviderKind.anthropic => '/v1/models',
        ApiProviderKind.gemini => '/models?pageSize=100',
        _ => '/models',
      };
      final data = await _getJson(
        Uri.parse('$base$path'),
        headers,
      ).timeout(_timeout);
      return _modelIds(data, provider, key);
    } on ApiProviderException {
      rethrow;
    } on TimeoutException {
      _client.fault = _ProbeFault.timeout;
      throw const ApiProviderException(
        'El proveedor tardó demasiado en responder.',
      );
    } on FormatException {
      throw const ApiProviderException(
        'El proveedor devolvió un catálogo inválido.',
      );
    } on Object {
      throw ApiProviderException(
        _client.fault?.message ?? 'Revisa la conexión o la URL del proveedor.',
      );
    }
  }

  /// Acota la descarga y evita presentar cuerpos de error enviados por terceros.
  Future<Map<String, dynamic>> _getJson(
    Uri uri,
    Map<String, String> headers,
  ) async {
    final request = http.Request('GET', uri)..headers.addAll(headers);
    final response = await _client.send(request);
    if (response.statusCode != 200) {
      throw ApiProviderException(_probeHttpMessage(response.statusCode));
    }
    final bytes = <int>[];
    await for (final chunk in response.stream) {
      if (bytes.length + chunk.length > _maxCatalogBytes) {
        throw const ApiProviderException(
          'El catálogo supera el tamaño permitido.',
        );
      }
      bytes.addAll(chunk);
    }
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic>) throw const FormatException();
    return decoded;
  }

  /// Extrae IDs del catálogo devuelto. Descarta contenido que refleje la clave.
  List<String> _modelIds(
    Map<String, dynamic> response,
    ApiProviderKind provider,
    String key,
  ) {
    final gemini = provider == ApiProviderKind.gemini;
    final entries = response[gemini ? 'models' : 'data'];
    if (entries is! List) throw const FormatException();
    final ids = <String>{};
    for (final entry in entries.whereType<Map>()) {
      final methods = entry['supportedGenerationMethods'];
      if (gemini && methods is List && !methods.contains('generateContent')) {
        continue;
      }
      final raw = entry[gemini ? 'name' : 'id'];
      if (raw is! String) continue;
      final id = gemini ? raw.replaceFirst(RegExp(r'^models/'), '') : raw;
      if (RegExp(r'^[A-Za-z0-9_.:/-]{1,180}$').hasMatch(id) &&
          !id.contains(key)) {
        ids.add(id);
      }
    }
    return ids.toList()..sort();
  }
}
