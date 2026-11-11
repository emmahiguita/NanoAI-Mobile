import 'dart:async';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../application/browser_privacy_shield_notifier.dart';
import '../../infrastructure/browser_request_blocker.dart';
import 'browser_webview_lifecycle_handler.dart';

/// Conecta el contexto vivo de la pestaña con la decisión Rust anterior a la red.
abstract final class BrowserWebViewRequestHandler {
  /// Lee preferencias actuales sin consultar el controlador desde su callback
  /// bloqueante de Android; cuenta únicamente respuestas realmente bloqueadas.
  static Future<WebResourceResponse?> intercept(
    BrowserWebViewLifecycleHandler handler,
    WebResourceRequest request,
  ) async {
    if (!handler.isAlive()) return null;
    final state = handler.ref.read(browserPrivacyShieldProvider);
    final pageUrl = handler.reportedUrl ?? handler.tab.url;
    return BrowserRequestBlocker.intercept(
      request,
      pageUrl: pageUrl,
      enabled: state.isEffectiveForUrl(pageUrl),
      onBlocked: () => unawaited(
        handler.ref
            .read(browserPrivacyShieldProvider.notifier)
            .recordBlocked(handler.tab.id),
      ),
    );
  }
}
