part of 'api_provider_probe.dart';

/// Traduce el estado HTTP sin mostrar cuerpos de error del proveedor.
String _probeHttpMessage(int status) => switch (status) {
  401 => 'HTTP 401. Revisa la clave del proveedor.',
  403 => 'HTTP 403. Revisa los permisos de la clave.',
  404 => 'HTTP 404. Revisa la ruta de la API o el ID del modelo.',
  429 => 'HTTP 429. Revisa la cuota o el límite de solicitudes.',
  503 =>
    'HTTP 503. El proveedor está temporalmente indisponible. Puedes elegir otro modelo.',
  _ => 'HTTP $status. El proveedor rechazó la solicitud.',
};

/// Registra solo metadatos acotados para distinguir catálogo, generación y error.
extension _ApiProbeDiagnostics on ApiProviderProbe {
  /// Usa el generador que también atiende el chat de Nano y conserva sus errores.
  Future<String> _generateTestResponse(
    ApiProviderSettingsStore store,
    ApiProviderConfig config,
    String key,
    String prompt,
    List<Map<String, String>> history,
  ) async {
    ApiProviderProbe.validateBase(config);
    final service = ApiProviderChatService(
      store: store,
      client: _client,
      requestTimeout: const Duration(seconds: 35),
    );
    try {
      return await service.generate(
        prompt: prompt,
        history: history,
        maxTokens: 512,
        configOverride: config,
        apiKeyOverride: key,
      );
    } on ApiProviderException catch (error) {
      final status = _client.lastStatus;
      if (status != null && (status < 200 || status >= 300)) {
        throw ApiProviderException(_probeHttpMessage(status));
      }
      if (error.message.contains('TimeoutException')) {
        _client.fault = _ProbeFault.timeout;
      }
      throw ApiProviderException(
        _client.fault?.message ?? 'El modelo devolvió una respuesta sin texto.',
      );
    } finally {
      service.close();
    }
  }

  Future<T> _observe<T>(
    ApiProviderKind provider,
    String phase,
    String key,
    Future<T> Function() operation,
  ) async {
    final watch = Stopwatch()..start();
    void emit(String outcome, {int? modelCount}) {
      if (!kDebugMode) return;
      debugPrint(
        'NanoApiProbe provider=${provider.name} phase=$phase outcome=$outcome '
        'status=${_client.lastStatus ?? '-'} ms=${watch.elapsedMilliseconds} '
        'models=${modelCount ?? '-'} fault=${_client.fault?.name ?? '-'}',
      );
    }

    emit('started');
    try {
      if (!RegExp(r'^[\x21-\x7E]+$').hasMatch(key)) {
        _client.fault = _ProbeFault.credentialFormat;
        throw ApiProviderException(_ProbeFault.credentialFormat.message);
      }
      final result = await operation();
      emit('ok', modelCount: result is List<String> ? result.length : null);
      return result;
    } on Object {
      final status = _client.lastStatus;
      emit(
        status != null && (status < 200 || status >= 300)
            ? 'http_error'
            : 'failed',
      );
      rethrow;
    }
  }
}

/// Clasifica los fallos de transporte sin copiar mensajes de sockets ni cabeceras.
enum _ProbeFault {
  credentialFormat(
    'Pega la clave sola, sin espacios ni caracteres invisibles.',
  ),
  dns('Nano no pudo resolver la dirección del proveedor.'),
  tls('Nano no pudo establecer una conexión HTTPS segura con el proveedor.'),
  network('Nano no pudo conectarse al proveedor. Revisa internet y VPN.'),
  request('Nano no pudo preparar la solicitud. Revisa la clave y la URL.'),
  timeout('El proveedor tardó demasiado en responder.'),
  unknown('La conexión se interrumpió antes de recibir respuesta.');

  const _ProbeFault(this.message);
  final String message;
}

/// Impide redirigir una comprobación autenticada fuera del destino elegido.
final class _ProbeHttpClient extends http.BaseClient {
  final _delegate = http.Client();
  int? lastStatus;
  _ProbeFault? fault;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    fault = null;
    lastStatus = null;
    try {
      request.followRedirects = false;
      final response = await _delegate.send(request);
      lastStatus = response.statusCode;
      return response;
    } on Object catch (error) {
      fault = switch (error) {
        TlsException() => _ProbeFault.tls,
        SocketException(:final message) when message.contains('host lookup') =>
          _ProbeFault.dns,
        SocketException() => _ProbeFault.network,
        FormatException() ||
        ArgumentError() ||
        StateError() => _ProbeFault.request,
        _ => _ProbeFault.unknown,
      };
      rethrow;
    }
  }

  @override
  void close() => _delegate.close();
}
