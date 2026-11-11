import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../infrastructure/browser_request_blocker.dart';
import '../../infrastructure/browser_security_firewall.dart';

/// El padre ya preparó Brave antes de autorizar window.open. iOS hereda sus
/// reglas nativas; Android necesita conectar el interceptor en la nueva vista.
class BrowserOAuthProtectedWebView extends StatelessWidget {
  const BrowserOAuthProtectedWebView({
    super.key,
    required this.windowId,
    required this.initialRequest,
    required this.onLoadStart,
    required this.onLoadStop,
    required this.onNavigate,
    required this.onError,
    required this.onClose,
  });

  static final _pages = Expando<String>();
  final int windowId;
  final URLRequest initialRequest;
  final void Function(InAppWebViewController, WebUri?) onLoadStart;
  final void Function(InAppWebViewController, WebUri?) onLoadStop;
  final Future<NavigationActionPolicy> Function(
    InAppWebViewController,
    NavigationAction,
  )
  onNavigate;
  final void Function(
    InAppWebViewController,
    WebResourceRequest,
    WebResourceError,
  )
  onError;
  final void Function(InAppWebViewController) onClose;

  /// Conserva validación OAuth, cierre y errores; solo añade filtrado de subrecursos.
  @override
  Widget build(BuildContext context) => InAppWebView(
    windowId: windowId,
    initialUrlRequest: initialRequest,
    initialSettings: BrowserSecurityFirewall.createWebViewSettings()
      ..useShouldInterceptRequest = true,
    onLoadStart: (controller, url) {
      _pages[controller] = url?.toString() ?? '';
      onLoadStart(controller, url);
    },
    onLoadStop: onLoadStop,
    shouldInterceptRequest: (controller, request) async {
      if (!context.mounted) return null;
      return BrowserRequestBlocker.intercept(
        request,
        pageUrl: _pages[controller] ?? initialRequest.url?.toString() ?? '',
        enabled: true,
        onBlocked: () {},
      );
    },
    shouldOverrideUrlLoading: onNavigate,
    onReceivedError: onError,
    onCloseWindow: onClose,
  );
}
