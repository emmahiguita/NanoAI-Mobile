// agy_bridge_server.dart — Puente HTTP local autenticado entre PTY `agy` y Nano Runtime.
//
// QUÉ HACE: Expone /agy, /agy/status, /agy/models, /agy/account y /v1/chat/completions
// en 127.0.0.1:7788 delegando siempre al motor real de Nano Mobile o cuentas web.
// CÓMO FUNCIONA: Protege todas las rutas con un token Bearer efímero de 256 bits,
// notifica cambios de cuenta/plan/modelo mediante [stateRevision] y falla explícitamente
// con HTTP 503 si no hay motor real ni cuenta web activa (cero simulaciones).
// POR QUÉ: Garantiza inferencia y cuentas reales con límite estricto < 200 líneas.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show ValueNotifier;

import '../../core/services/llm_engine_client.dart';
import 'agy_session_helper.dart';
import 'local_cli_registry.dart';

part 'agy_bridge_handlers.part.dart';
part 'agy_bridge_account_handlers.part.dart';
part 'agy_bridge_openai.part.dart';

typedef AgyEngineReadyCallback = Future<bool> Function();
typedef AgyWebAiFallback = Future<String?> Function(String prompt);
typedef AgyAccountActionCallback = Future<AgyAccountActionResult> Function(String action);
typedef AgySubscriptionProbeCallback = Future<({String? plan, String? model})> Function();

/// Servidor HTTP local autenticado para el cliente CLI `agy` en PTY.
class AgyBridgeServer {
  static const int _port = 7788;
  static final AgyBridgeServer instance = AgyBridgeServer._();

  AgyBridgeServer._();

  /// Revisión reactiva incrementada al cambiar cuenta, suscripción o modelo.
  final ValueNotifier<int> stateRevision = ValueNotifier<int>(0);

  HttpServer? _server;
  Future<bool>? _starting;
  Object? _callbackOwner;
  LLMEngineClient? _engine;
  AgyEngineReadyCallback? _ensureEngineReady;
  AgyWebAiFallback? _webAiFallback;
  AgyAccountActionCallback? _accountAction;
  AgySubscriptionProbeCallback? _probeSubscription;
  String _baseDir = '';
  String _activeModel = 'Nano Runtime activo';
  String? _accountEmail;
  String? _subscriptionPlan;
  String? _geminiModel;
  String? _sessionToken;

  bool get isRunning => _server != null;
  bool get hasEngine => _engine != null;
  int get port => _port;
  String get activeModel => _activeModel;
  String? get accountEmail => _accountEmail;
  String? get subscriptionPlan => _subscriptionPlan;
  String? get geminiModel => _geminiModel;
  String? get sessionToken => _sessionToken;

  void _notifyStateChanged() => stateRevision.value++;

  /// Sincroniza el correo de la cuenta activa de la app con el bridge CLI.
  void setAccountEmail(String? email) {
    final trimmed = email?.trim() ?? '';
    final next = trimmed.isEmpty ? null : trimmed;
    if (_accountEmail == next) return;
    _accountEmail = next;
    _subscriptionPlan = null;
    _geminiModel = null;
    _notifyStateChanged();
  }

  /// Actualiza el plan y modelo reales observados en la sesión de Gemini Web.
  void setSubscriptionInfo({String? plan, String? model}) {
    final nextPlan = plan?.trim();
    final nextModel = model?.trim();
    if (_subscriptionPlan == nextPlan && _geminiModel == nextModel) return;
    if (nextPlan != null && nextPlan.isNotEmpty) _subscriptionPlan = nextPlan;
    if (nextModel != null && nextModel.isNotEmpty) _geminiModel = nextModel;
    _notifyStateChanged();
  }

  /// Actualiza la etiqueta visible del modelo activo sin reiniciar el servidor.
  void updateModelLabel(String? modelLabel) {
    final clean = modelLabel?.trim() ?? '';
    if (clean.isEmpty || _activeModel == clean) return;
    _activeModel = clean;
    _notifyStateChanged();
  }

  static String _generateToken() {
    final rng = Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  /// Inicia el bridge en 127.0.0.1:7788 serializando llamadas concurrentes.
  Future<bool> start({
    Object? owner,
    LLMEngineClient? engine,
    AgyEngineReadyCallback? ensureEngineReady,
    AgyWebAiFallback? webAiFallback,
    AgyAccountActionCallback? accountAction,
    AgySubscriptionProbeCallback? probeSubscription,
    String? baseDir,
    String? modelLabel,
  }) async {
    if (owner != null) _callbackOwner = owner;
    if (engine != null) _engine = engine;
    if (ensureEngineReady != null) _ensureEngineReady = ensureEngineReady;
    if (webAiFallback != null) _webAiFallback = webAiFallback;
    if (accountAction != null) _accountAction = accountAction;
    if (probeSubscription != null) _probeSubscription = probeSubscription;
    if (baseDir != null && baseDir.isNotEmpty) _baseDir = baseDir;
    final cleanLabel = modelLabel?.trim() ?? '';
    if (cleanLabel.isNotEmpty) _activeModel = cleanLabel;
    if (_server != null) {
      _sessionToken ??= _generateToken();
      _notifyStateChanged();
      return true;
    }
    final pending = _starting;
    if (pending != null) return pending;
    final future = _bindServer();
    _starting = future;
    try {
      return await future;
    } finally {
      if (identical(_starting, future)) _starting = null;
    }
  }

  Future<bool> _bindServer() async {
    try {
      _sessionToken = _generateToken();
      _server = await HttpServer.bind(InternetAddress.loopbackIPv4, _port);
      _serve(_server!);
      _notifyStateChanged();
      return true;
    } catch (_) {
      _server = null;
      _sessionToken = null;
      return false;
    }
  }

  /// Libera callbacks ligados a un State de Flutter al cerrarse esa pestaña
  /// para evitar fugas de memoria sin detener el bridge si otra pestaña lo usa.
  void detachOwner(Object owner) {
    if (!identical(_callbackOwner, owner)) return;
    _callbackOwner = null;
    _ensureEngineReady = null;
    _webAiFallback = null;
    _accountAction = null;
    _probeSubscription = null;
  }

  /// Detiene el servidor HTTP, revoca el token efímero y libera callbacks retenidos.
  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
    _starting = null;
    _callbackOwner = null;
    _engine = null;
    _ensureEngineReady = null;
    _webAiFallback = null;
    _accountAction = null;
    _probeSubscription = null;
    _baseDir = '';
    _sessionToken = null;
    _accountEmail = null;
    _subscriptionPlan = null;
    _geminiModel = null;
    _activeModel = 'Nano Runtime activo';
    _notifyStateChanged();
  }

  bool _isAuthorized(HttpRequest req) {
    if (req.headers.value('origin') != null) return false;
    final expected = _sessionToken;
    if (expected == null || expected.isEmpty) return false;
    final auth = req.headers.value(HttpHeaders.authorizationHeader) ?? '';
    if (!auth.startsWith('Bearer ')) return false;
    return _constantTimeEquals(auth.substring(7).trim(), expected);
  }
}
