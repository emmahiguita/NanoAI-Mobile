// whatsapp_web_adapter_nav.part.dart — Navegación DOM y retroceso nativo para WhatsApp Web.
//
// QUÉ HACE: Sincroniza el estado lista/conversación (`WhatsAppNavEvent`) y maneja `handleBackPress`.
// CÓMO FUNCIONA: Verifica el DOM real antes de consumir el botón Atrás para no bloquear la pantalla QR.
// POR QUÉ EXISTE: Aplica SRP manteniendo `whatsapp_web_adapter.dart` bajo 200 líneas.

part of 'whatsapp_web_adapter.dart';

extension WhatsAppWebAdapterNav on WhatsAppWebAdapter {
  /// Sincroniza la clase CSS en el body para alternar entre lista o chat fullscreen.
  Future<void> syncNavigationState(WhatsAppNavState state) async {
    _navState = state;
    final ctrl = _controller;
    if (ctrl == null || _displayMode == WhatsAppDisplayMode.originalFallback) {
      return;
    }

    final isChat = state == WhatsAppNavState.conversation;
    await ctrl.evaluateJavascript(
      source: '''
      document.body.classList.toggle('nano-view-chat', $isChat);
      document.body.classList.toggle('nano-view-list', ${!isChat});
      window.__nanoWaForceList = ${!isChat};
      ''',
    );
  }

  /// Registra el receptor idempotente de cambios de navegación desde el DOM.
  void _registerNavEventHandler(
    InAppWebViewController ctrl, {
    required void Function(WhatsAppNavState) onNavChanged,
  }) {
    ctrl.removeJavaScriptHandler(handlerName: 'WhatsAppNavEvent');
    ctrl.addJavaScriptHandler(
      handlerName: 'WhatsAppNavEvent',
      callback: (args) {
        if (args.isEmpty || args.first is! Map) return null;
        final map = Map<String, dynamic>.from(args.first as Map);
        final nextState = map['isChatOpen'] == true
            ? WhatsAppNavState.conversation
            : WhatsAppNavState.chatList;
        if (nextState != _navState) {
          _navState = nextState;
          if (_displayMode != WhatsAppDisplayMode.originalFallback) {
            syncNavigationState(nextState);
          }
          onNavChanged(nextState);
        }
        return null;
      },
    );
  }

  /// Intercepta toques en elementos de chat para activar el modo conversación automáticamente.
  Future<void> setupDomObserver({
    required void Function(WhatsAppNavState) onNavChanged,
  }) async {
    final ctrl = _controller;
    if (ctrl == null) return;
    _registerNavEventHandler(ctrl, onNavChanged: onNavChanged);
    await ctrl.evaluateJavascript(
      source: WhatsAppWebScripts.buildObserverScript(),
    );
  }

  /// Detiene solo los observadores de navegación al salir de la ruta para ahorrar batería y CPU.
  Future<void> suspendDomObserver() async {
    final ctrl = _controller;
    if (ctrl == null) return;
    ctrl.removeJavaScriptHandler(handlerName: 'WhatsAppNavEvent');
    await ctrl.evaluateJavascript(
      source: WhatsAppWebScripts.buildSuspendObserverScript(),
    );
  }

  /// Cierra la conversación activa en WhatsApp Web simulando el retroceso nativo.
  Future<bool> handleBackPress() async {
    final ctrl = _controller;
    if (ctrl == null) return false;

    if (_displayMode == WhatsAppDisplayMode.originalFallback) {
      final wasWebChat = await ctrl.evaluateJavascript(
        source: "document.body.classList.contains('nano-web-chat')",
      );
      if (wasWebChat == true) {
        await ctrl.evaluateJavascript(
          source: WhatsAppWebScripts.buildBackPressScript(),
        );
        _navState = WhatsAppNavState.chatList;
        return true;
      }
      _navState = WhatsAppNavState.chatList;
      return false;
    }

    // Verifica que realmente exista un chat abierto en el DOM (no la pantalla QR).
    final hasDomChat = await ctrl.evaluateJavascript(
      source:
          "!!document.getElementById('main') && document.body.classList.contains('nano-view-chat')",
    );
    if (_navState == WhatsAppNavState.conversation && hasDomChat == true) {
      await ctrl.evaluateJavascript(
        source: WhatsAppWebScripts.buildBackPressScript(),
      );
      await syncNavigationState(WhatsAppNavState.chatList);
      return true;
    }
    _navState = WhatsAppNavState.chatList;
    return false;
  }
}
