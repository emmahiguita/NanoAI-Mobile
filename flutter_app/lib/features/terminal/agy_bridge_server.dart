// agy_bridge_server.dart — Puente HTTP local autenticado entre PTY `agy` y Nano Runtime.
//
// QUÉ HACE: Expone /agy, /agy/status y /agy/models en 127.0.0.1:7788 delegando
// siempre al LLMEngineClient enrutado de Nano Mobile.
// POR QUÉ: Protege el motor LLM local/cloud frente a apps locales mediante un
// token Bearer efímero por sesión (< 200 líneas).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../../core/services/llm_engine_client.dart';
import 'agy_agent_logic.dart';
import 'agy_session_helper.dart';

part 'agy_bridge_handlers.part.dart';

typedef AgyEngineReadyCallback = Future<bool> Function();
typedef AgyWebAiFallback = Future<String?> Function(String prompt);

/// Servidor HTTP local autenticado para el cliente CLI `agy` en PTY.
class AgyBridgeServer {
  static const int _port = 7788;
  static final AgyBridgeServer instance = AgyBridgeServer._();

  AgyBridgeServer._();

  HttpServer? _server;
  LLMEngineClient? _engine;
  AgyEngineReadyCallback? _ensureEngineReady;
  AgyWebAiFallback? _webAiFallback;
  String _activeModel = 'Modelo activo de Nano';
  String? _accountEmail;
  String? _sessionToken;

  bool get isRunning => _server != null;
  bool get hasEngine => _engine != null;
  int get port => _port;
  String get activeModel => _activeModel;
  String? get accountEmail => _accountEmail;
  String? get sessionToken => _sessionToken;

  /// Sincroniza el correo de la cuenta activa de la app con el bridge CLI.
  void setAccountEmail(String? email) {
    final trimmed = email?.trim() ?? '';
    _accountEmail = trimmed.isEmpty ? null : trimmed;
  }

  /// Genera un token criptográfico efímero de 256 bits para la sesión local.
  static String _generateToken() {
    final rng = Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  /// Comparación en tiempo constante para evitar ataques de timing sobre el token.
  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  /// Inicia el bridge en 127.0.0.1:7788 y asocia el motor LLM activo.
  Future<bool> start({
    LLMEngineClient? engine,
    AgyEngineReadyCallback? ensureEngineReady,
    AgyWebAiFallback? webAiFallback,
    String? modelLabel,
  }) async {
    if (engine != null) _engine = engine;
    if (ensureEngineReady != null) _ensureEngineReady = ensureEngineReady;
    if (webAiFallback != null) _webAiFallback = webAiFallback;
    final cleanLabel = modelLabel?.trim() ?? '';
    if (cleanLabel.isNotEmpty) _activeModel = cleanLabel;
    if (_server != null) {
      _sessionToken ??= _generateToken();
      return true;
    }
    try {
      _sessionToken = _generateToken();
      _server = await HttpServer.bind(InternetAddress.loopbackIPv4, _port);
      _serve(_server!);
      return true;
    } catch (_) {
      _server = null;
      _sessionToken = null;
      return false;
    }
  }

  /// Detiene el servidor HTTP y revoca el token efímero de sesión.
  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
    _engine = null;
    _ensureEngineReady = null;
    _sessionToken = null;
    _accountEmail = null;
    _activeModel = 'Modelo activo de Nano';
  }

  bool _isAuthorized(HttpRequest req) {
    final expected = _sessionToken;
    if (expected == null || expected.isEmpty) return false;
    final auth = req.headers.value(HttpHeaders.authorizationHeader) ?? '';
    if (!auth.startsWith('Bearer ')) return false;
    final provided = auth.substring(7).trim();
    return _constantTimeEquals(provided, expected);
  }

  void _serve(HttpServer server) {
    server.listen((req) async {
      try {
        if (!_isAuthorized(req)) {
          await _respondJson(req.response, 401, {
            'status': 'UNAUTHORIZED',
            'error': 'Token Bearer de sesión ausente o inválido',
          });
          return;
        }
        if (req.method == 'POST' && req.uri.path == '/agy') {
          await _handleAgy(req);
        } else if (req.method == 'POST' &&
            req.uri.path == '/v1/chat/completions') {
          await _handleOpenAiChat(req);
        } else if (req.method == 'GET' && req.uri.path == '/agy/status') {
          await _handleStatus(req);
        } else if (req.method == 'GET' &&
            (req.uri.path == '/agy/models' || req.uri.path == '/v1/models')) {
          await _handleModels(req);
        } else if (req.method == 'GET' && req.uri.path == '/agy/account') {
          await _handleAccount(req);
        } else {
          await _respondJson(req.response, 404, {'error': 'Ruta no encontrada'});
        }
      } catch (error) {
        await _respondJson(req.response, 500, {
          'status': 'ERROR',
          'error': 'Fallo interno del bridge: $error',
        });
      }
    }, onError: (_) {});
  }
}
