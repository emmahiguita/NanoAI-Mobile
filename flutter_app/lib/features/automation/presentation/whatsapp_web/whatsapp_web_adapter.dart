// whatsapp_web_adapter.dart
//
// QUÉ HACE:
// Adaptador de infraestructura visual y navegación para web.whatsapp.com en Nano Mobile.
//
// CÓMO FUNCIONA:
// - Restringe la navegación a dominios legítimos HTTPS de WhatsApp.
// - Carga y almacena en caché las hojas de estilo responsive (mobile.css / tablet.css).
// - Delega la generación de scripts de inyección a WhatsAppWebScripts.
// - Sincroniza bidireccionalmente la máquina de estados de navegación (chatList <-> conversation)
//   entre Flutter y el DOM de WhatsApp Web sin latencia.
//
// POR QUÉ:
// Aplica SOLID (SRP, DIP) desacoplando la lógica de scripts y tipos en módulos dedicados.
// Garantiza un mantenimiento predecible con código testeado bajo 200 líneas.

import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'models/whatsapp_web_types.dart';
import 'scripts/whatsapp_web_scripts.dart';

export 'models/whatsapp_web_types.dart';

part 'whatsapp_web_adapter_nav.part.dart';

class WhatsAppWebAdapter {
  static const String entryUrl = 'https://web.whatsapp.com';
  static const List<String> allowedHosts = [
    'web.whatsapp.com',
    'whatsapp.com',
    'www.whatsapp.com',
  ];

  InAppWebViewController? _controller;
  WhatsAppDisplayMode _displayMode = WhatsAppDisplayMode.mobile;
  WhatsAppNavState _navState = WhatsAppNavState.chatList;
  static final Map<String, String> _cssCache = <String, String>{};

  WhatsAppDisplayMode get displayMode => _displayMode;
  WhatsAppNavState get navState => _navState;
  bool get isConversationActive => _navState == WhatsAppNavState.conversation;

  void attachController(InAppWebViewController controller) {
    _controller = controller;
  }

  void detachController() {
    _controller = null;
  }

  /// Valida rigurosamente que el scheme sea https y el host pertenezca a WhatsApp.
  static bool isAllowedUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || uri.scheme.toLowerCase() != 'https') return false;
    final host = uri.host.toLowerCase();
    return allowedHosts.any(
      (allowed) => host == allowed || host.endsWith('.$allowed'),
    );
  }

  /// Inyecta el CSS responsive desde assets según la orientación.
  Future<void> applyResponsiveCss({required bool useTabletLayout}) async {
    final ctrl = _controller;
    if (ctrl == null) return;
    try {
      final path = useTabletLayout
          ? 'assets/browser_adapters/whatsapp/tablet.css'
          : 'assets/browser_adapters/whatsapp/mobile.css';
      final css = _cssCache[path] ??= await rootBundle.loadString(path);
      final encodedCss = jsonEncode(css);
      final variant = useTabletLayout ? 'tablet' : 'mobile';

      final script = WhatsAppWebScripts.buildResponsiveScript(
        encodedCss: encodedCss,
        variant: variant,
      );
      await ctrl.evaluateJavascript(source: script);
      _displayMode = useTabletLayout
          ? WhatsAppDisplayMode.tablet
          : WhatsAppDisplayMode.mobile;
      await syncNavigationState(_navState);
    } catch (_) {
      _displayMode = WhatsAppDisplayMode.originalFallback;
    }
  }

  /// Restaura la vista web de fábrica (100% nativa en escritorio o rail en móvil).
  /// Mantiene [WhatsAppNavEvent] activo para que la barra superior refleje el estado real.
  Future<void> restoreOriginalMode({
    bool isNativeDesktop = false,
    void Function(WhatsAppNavState)? onNavChanged,
  }) async {
    final ctrl = _controller;
    if (ctrl == null) return;
    await suspendDomObserver();
    _displayMode = WhatsAppDisplayMode.originalFallback;
    if (onNavChanged != null) {
      _registerNavEventHandler(ctrl, onNavChanged: onNavChanged);
    }
    await ctrl.evaluateJavascript(
      source: WhatsAppWebScripts.buildRestoreOriginalScript(
        isNativeDesktop: isNativeDesktop,
      ),
    );
    final hasChat = await ctrl.evaluateJavascript(
      source: "document.body.classList.contains('nano-web-chat')",
    );
    _navState = hasChat == true
        ? WhatsAppNavState.conversation
        : WhatsAppNavState.chatList;
    onNavChanged?.call(_navState);
  }
}
