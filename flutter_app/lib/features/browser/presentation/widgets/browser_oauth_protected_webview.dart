import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../../browser_ai/application/browser_oauth_helper.dart';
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
    initialSettings: BrowserSecurityFirewall.createWebViewSettings(
      userAgent: BrowserOAuthHelper.safeMobileUserAgent,
      allowThirdPartyCookies: true,
      enableOAuthPopups: true,
      enableAdBlock: false,
    ),
    onLoadStart: (controller, url) {
      _pages[controller] = url?.toString() ?? '';
      onLoadStart(controller, url);
    },
    onLoadStop: onLoadStop,
    shouldOverrideUrlLoading: onNavigate,
    onReceivedError: onError,
    onCloseWindow: onClose,
  );
}
