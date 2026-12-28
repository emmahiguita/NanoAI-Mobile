/// Coordina el WebView vinculado; retiene su identidad y delega parsing/envíos.
///
/// QUÉ HACE:
/// Gestiona el enlace con `InAppWebViewController`, escucha eventos JS de WhatsApp Web,
/// persiste en caché los resúmenes de conversación por cuenta y despacha textos/multimedia.
///
/// CÓMO FUNCIONA:
/// Expone streams reactivos `sessionStream` y `conversationsStream` y libera sus recursos en `dispose()`.
///
/// POR QUÉ EXISTE:
/// Centraliza el puente bidireccional entre el motor de automatización y WhatsApp Web (< 199 líneas).
library;

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../domain/whatsapp_media_payload.dart';
import 'whatsapp_web_bridge_actions.dart';
import 'whatsapp_web_conversation_cache.dart';
import 'whatsapp_web_js_bridge.dart';
import 'whatsapp_web_conversation_decoder.dart';
import 'whatsapp_web_conversation_snapshot.dart';
import 'whatsapp_web_message_transport.dart';
import 'whatsapp_web_observer_access.dart';

export 'whatsapp_web_conversation_decoder.dart'
    show WhatsAppWebConversationSummary;

final class WhatsAppWebBridgeController {
  InAppWebViewController? _controller;
  final _sessionController = StreamController<WhatsAppWebSessionInfo>.broadcast();
  final _conversationsController =
      StreamController<List<WhatsAppWebConversationSummary>>.broadcast();
  WhatsAppWebSessionInfo _currentSession = const WhatsAppWebSessionInfo(
    status: WhatsAppWebSessionStatus.disconnected,
  );
  List<WhatsAppWebConversationSummary> _currentConversations = const [];
  String? _conversationAccount;
  bool _conversationFeedEnabled = false;
  WhatsAppWebBridgeController();

  InAppWebViewController? get retainedController => _controller;
  WhatsAppWebSessionInfo get currentSession => _currentSession;
  Stream<WhatsAppWebSessionInfo> get sessionStream => _sessionController.stream;
  List<WhatsAppWebConversationSummary> get currentConversations => _currentConversations;
  String? get conversationAccount => _conversationAccount;
  Stream<List<WhatsAppWebConversationSummary>> get conversationsStream =>
      _conversationsController.stream;

  /// Enlaza el controlador activo del WebView y sincroniza el observador del DOM.
  void attachController(InAppWebViewController controller) {
    _controller = controller;
    WhatsAppWebBridgeActions.registerJsHandlers(
      controller,
      onSessionChanged: _updateSession,
      isFeedEnabled: () => _conversationFeedEnabled,
      onConversations: _handleConversationEvent,
    );
    unawaited(_syncConversationObserver());
  }

  /// Desvincula la referencia al controlador nativo al desmontar la vista.
  void detachController() => _controller = null;

  // Una única publicación por snapshot recibido y reconocido por Flutter.
  void _handleConversationEvent(Object? rawValue, String account) {
    // Otra cuenta vinculada no hereda los chats de la anterior.
    final previous =
        account.isNotEmpty && _conversationAccount != null && _conversationAccount != account
            ? const <WhatsAppWebConversationSummary>[]
            : _currentConversations;
    if (account.isNotEmpty) _conversationAccount = account;
    final changed = _publishConversations(
      WhatsAppWebConversationDecoder().decode(rawValue, previous),
    );
    if (!changed) return;
    unawaited(
      WhatsAppWebConversationCache.save(_conversationAccount, _currentConversations),
    );
    debugPrint('[wa-web-feed] received rows=${_currentConversations.length}');
  }

  bool _publishConversations(List<WhatsAppWebConversationSummary> value) {
    if (WhatsAppWebConversationSnapshot.same(_currentConversations, value)) return false;
    _currentConversations = List.unmodifiable(value);
    if (!_conversationsController.isClosed) _conversationsController.add(_currentConversations);
    return true;
  }

  /// Activa o pausa la observación en tiempo real del listado de chats.
  /// Al desactivar, purga también la caché local de previews en SharedPreferences.
  Future<void> setConversationFeedEnabled(bool enabled) async {
    _conversationFeedEnabled = enabled;
    if (!enabled) {
      _publishConversations(const []);
      unawaited(WhatsAppWebConversationCache.clear());
    } else if (_currentConversations.isEmpty) {
      final cached = await WhatsAppWebConversationCache.restore();
      if (cached != null && _currentConversations.isEmpty && _conversationFeedEnabled) {
        _conversationAccount = cached.account;
        _publishConversations(cached.items);
      }
    }
    await _syncConversationObserver(failOnError: true);
  }

  Future<void> _syncConversationObserver({bool failOnError = false}) async {
    final ctrl = _controller;
    if (ctrl == null) return;
    try {
      final applied = await WhatsAppWebObserverAccess.evaluate(
        ctrl,
        _conversationFeedEnabled
            ? WhatsAppWebJsBridge.conversationObserverScript
            : WhatsAppWebJsBridge.stopConversationObserverScript,
      );
      if (!applied) throw StateError('WebView observer not applied');
      debugPrint('[wa-web-feed] observer enabled=$_conversationFeedEnabled');
    } catch (error) {
      debugPrint('[wa-web-feed] observer failed type=${error.runtimeType}');
      if (failOnError) rethrow;
    }
  }

  void _updateSession(WhatsAppWebSessionInfo info) {
    _currentSession = info;
    if (!_sessionController.isClosed) _sessionController.add(info);
  }

  /// Inyecta el script de observación únicamente si el origen HTTPS es `web.whatsapp.com`.
  Future<void> onPageFinished(String? url) async {
    final uri = url == null ? null : Uri.tryParse(url.trim());
    final host = uri?.host.toLowerCase() ?? '';
    if (uri?.scheme.toLowerCase() == 'https' &&
        (host == 'web.whatsapp.com' || host.endsWith('.web.whatsapp.com'))) {
      await _controller?.evaluateJavascript(
        source: WhatsAppWebJsBridge.sessionObserverScript,
      );
      await _syncConversationObserver();
    }
  }

  /// Delega el envío multimedia verificando sesión y cuenta vinculada.
  Future<bool> sendMedia(
    WhatsAppMediaPayload payload, {
    required String recipientPhone,
  }) => WhatsAppWebMessageTransport.sendMedia(
    _controller,
    _currentSession.isConnected,
    payload,
    recipientPhone: recipientPhone,
    expectedAccount: _conversationAccount ?? '',
  );

  Future<bool> sendText(String text, {required String recipientPhone}) =>
      WhatsAppWebMessageTransport.sendText(
        _controller,
        _currentSession.isConnected,
        text,
        recipientPhone: recipientPhone,
        expectedAccount: _conversationAccount ?? '',
      );

  /// Despacha texto por título visible del chat (grupos o contactos sin número).
  Future<bool> sendTextByTitle(String text, {required String chatTitle}) =>
      WhatsAppWebMessageTransport.sendTextByTitle(
        _controller,
        _currentSession.isConnected,
        text,
        chatTitle: chatTitle,
        expectedAccount: _conversationAccount ?? '',
      );

  Future<bool> switchToPhoneLinking() =>
      WhatsAppWebBridgeActions.switchToPhoneLinking(_controller);
  Future<Uint8List?> captureScreen() =>
      WhatsAppWebBridgeActions.captureScreen(_controller);
  Future<String?> getPairingCode() =>
      WhatsAppWebBridgeActions.getPairingCode(_controller);
  Future<void> reloadSession() =>
      WhatsAppWebBridgeActions.reloadSession(_controller);

  /// Cierra los StreamControllers y limpia referencias al destruir el controlador.
  void dispose() {
    _sessionController.close();
    _conversationsController.close();
    _controller = null;
  }
}

/// Instancia singleton para el bridge de WhatsApp Web.
final whatsAppWebBridgeController = WhatsAppWebBridgeController();
