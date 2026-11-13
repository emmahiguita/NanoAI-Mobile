import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../application/browser_privacy_shield_notifier.dart';
import '../../application/browser_tab_notifier.dart';
import '../../application/browser_webview_registry.dart';
import '../../infrastructure/browser_system_web_session.dart';
import '../../infrastructure/browser_webkit_bridge.dart';
import 'browser_webview_lifecycle_handler.dart';

/// Espera al bloqueo nativo antes de iniciar cargas manuales o de identidad iOS.
abstract final class BrowserWebViewCreationHandler {
  /// Conserva sesiones existentes; una vista nueva iOS empieza vacía y protegida.
  static Future<void> attach(
    InAppWebViewController controller, {
    required BrowserWebViewLifecycleHandler handler,
    required BrowserWebViewRegistry registry,
    required bool initialized,
    required bool prepareInitial,
    required bool pause,
  }) async {
    try {
      if (BrowserWebkitBridge.required) {
        await WidgetsBinding.instance.endOfFrame;
        if (!handler.isAlive()) return;
        final shield = handler.ref.read(browserPrivacyShieldProvider);
        await BrowserWebkitBridge.bind(
          controller,
          enabled: shield.isEffectiveForUrl(handler.tab.url),
        );
      }
      if (!handler.isAlive()) return;
      // Publicar antes permitiría que otros dueños navegaran durante el bind.
      handler.onWebViewCreated(controller);
      pause
          ? registry.pauseTab(handler.tab.id)
          : registry.resumeTab(handler.tab.id);
      if (initialized) {
        final url = (await controller.getUrl())?.toString();
        if (url != null && url.isNotEmpty && url != 'about:blank') return;
      }
      final address = BrowserWebkitBridge.required
          ? BrowserSystemWebSession.initialYouTubeAddress(handler.tab.url)
          : handler.tab.url;
      if (prepareInitial) {
        await handler.identity.loadInitial(controller, address);
      } else if (BrowserWebkitBridge.required || initialized) {
        await controller.loadUrl(
          urlRequest: URLRequest(url: WebUri(address)),
        );
      }
    } catch (error) {
      if (!handler.isAlive()) return;
      debugPrint('Nano Browser: no se pudo preparar la vista ($error).');
      handler.ref
          .read(browserTabProvider.notifier)
          .updateTabById(
            handler.tab.id,
            hasError: true,
            isLoading: false,
            errorMessage: 'No se pudo iniciar la página. Pulsa Reintentar.',
          );
    }
  }
}
