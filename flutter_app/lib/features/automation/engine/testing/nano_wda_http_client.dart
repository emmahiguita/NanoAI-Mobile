// nano_wda_http_client.dart — Cliente HTTP determinista para WebDriverAgent (iOS).
//
// QUÉ HACE:
// Encapsula las llamadas HTTP W3C/WDA hacia un runner iOS (`127.0.0.1:8100` en modo
// on-device sideload o `<host>:8100` en modo host con `pymobiledevice3`), gestionando
// sesión activa, timeouts estrictos y liberación determinista del cliente HTTP.
//
// CÓMO FUNCIONA:
// Usa `package:http` (ya incluido en el proyecto) con recuperación automática de
// `sessionId` si WDA se reinicia o devuelve `invalid session id`.
//
// POR QUÉ EXISTE:
// Separa el transporte HTTP/WDA de la lógica de alto nivel de [NanoIosWdaQaDriver]
// manteniendo ambos módulos bajo el límite `< 200` líneas (SRP).
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

/// Transporte HTTP ligero para interactuar con `WebDriverAgentRunner` en iOS.
final class NanoWdaHttpClient {
  NanoWdaHttpClient({
    this.baseUrl = 'http://127.0.0.1:8100',
    http.Client? client,
    this.requestTimeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final Duration requestTimeout;
  final http.Client _client;
  String? _sessionId;

  /// Comprueba si el servidor WDA responde en `/status`.
  Future<bool> isReachable() async {
    final res = await _getJson('/status');
    return res != null && res['value'] != null;
  }

  /// Obtiene o crea un `sessionId` válido en WDA.
  Future<String?> ensureSession() async {
    if (_sessionId != null && _sessionId!.isNotEmpty) return _sessionId;
    final status = await _getJson('/status');
    final existing = (status?['sessionId'] ?? '').toString().trim();
    if (existing.isNotEmpty) {
      _sessionId = existing;
      return _sessionId;
    }
    final created = await _postJson('/session', {'capabilities': <String, dynamic>{}});
    final sid = (created?['sessionId'] ?? (created?['value'] as Map?)?['sessionId'] ?? '')
        .toString()
        .trim();
    if (sid.isNotEmpty) _sessionId = sid;
    return _sessionId;
  }

  /// Devuelve el árbol de accesibilidad en formato XML (ruta rápida en WDA).
  Future<String?> fetchSourceXml() async {
    final res = await _getJson('/source?format=xml');
    final value = res?['value'];
    return value is String && value.isNotEmpty ? value : null;
  }

  /// Captura pantalla actual en PNG codificado en Base64.
  Future<String?> fetchScreenshotBase64() async {
    final res = await _getJson('/screenshot');
    final value = res?['value'];
    return value is String && value.isNotEmpty ? value : null;
  }

  /// Ejecuta un POST dentro de la sesión activa de WDA.
  Future<bool> postSessionAction(String subPath, Map<String, dynamic> body) async {
    final sid = await ensureSession();
    if (sid == null) return false;
    final res = await _postJson('/session/$sid$subPath', body);
    if (res == null) {
      _sessionId = null;
      return false;
    }
    final err = (res['value'] is Map) ? (res['value'] as Map)['error'] : null;
    if (err != null) {
      if (err.toString().contains('invalid session')) _sessionId = null;
      return false;
    }
    return true;
  }

  /// Abre una URL en iOS usando la sesión WDA.
  Future<bool> openUrl(String url) => postSessionAction('/url', {'url': url});

  /// Lanza una app iOS por su `bundleId`.
  Future<bool> launchApp(String bundleId) =>
      postSessionAction('/wda/apps/launch', {'bundleId': bundleId});

  /// Termina una app iOS por su `bundleId`.
  Future<bool> terminateApp(String bundleId) =>
      postSessionAction('/wda/apps/terminate', {'bundleId': bundleId});

  /// Ejecuta un toque táctil en coordenadas lógicas ([x], [y]).
  Future<bool> tapAt(int x, int y) => postSessionAction('/wda/tap/0', {'x': x, 'y': y});

  /// Ejecuta pulsación larga en ([x], [y]) durante [durationSeconds].
  Future<bool> longPressAt(int x, int y, {double durationSeconds = 0.8}) =>
      postSessionAction('/wda/touchAndHold', {
        'x': x,
        'y': y,
        'duration': durationSeconds,
      });

  /// Escribe texto usando la entrada de teclado WDA.
  Future<bool> typeKeys(String text) => postSessionAction('/wda/keys', {
        'value': text.split(''),
      });

  /// Realiza un gesto de arrastre desde ([fromX], [fromY]) hasta ([toX], [toY]).
  Future<bool> drag({
    required int fromX,
    required int fromY,
    required int toX,
    required int toY,
    double durationSeconds = 0.35,
  }) =>
      postSessionAction('/wda/dragfromtoforduration', {
        'fromX': fromX,
        'fromY': fromY,
        'toX': toX,
        'toY': toY,
        'duration': durationSeconds,
      });

  /// Libera sockets del cliente HTTP de forma determinista.
  void dispose() => _client.close();

  Future<Map<String, dynamic>?> _getJson(String path) async {
    try {
      final resp = await _client.get(Uri.parse('$baseUrl$path')).timeout(requestTimeout);
      if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
      final decoded = jsonDecode(resp.body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> _postJson(String path, Map<String, dynamic> body) async {
    try {
      final resp = await _client
          .post(
            Uri.parse('$baseUrl$path'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(requestTimeout);
      if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
      final decoded = jsonDecode(resp.body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }
}
