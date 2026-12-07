// QUÉ: Capa emergente que aloja el popup nativo del flujo OAuth federado.
// CÓMO: Abre ventana segura vinculada al windowId con timeout y guardia de navegación.
// POR QUÉ: Permite autenticación con Google/OAuth sin romper la sesión del marco principal (< 180 líneas).

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../domain/browser_navigation_policy.dart';
import '../../domain/tiktok_web_policy.dart';
import '../../infrastructure/browser_google_web_session.dart';
import '../../infrastructure/browser_security_firewall.dart';
import 'browser_oauth_protected_webview.dart';

class BrowserOAuthPopupLayer extends StatefulWidget {
  const BrowserOAuthPopupLayer({
    super.key,
    required this.windowId,
    required this.initialRequest,
    required this.onPopupClosed,
    required this.onPopupCompleted,
    this.onGoogleSignIn,
  });

  final int windowId;
  final URLRequest initialRequest;
  final VoidCallback onPopupClosed;
  final VoidCallback onPopupCompleted;
  final VoidCallback? onGoogleSignIn;

  @override
  State<BrowserOAuthPopupLayer> createState() => _BrowserOAuthPopupLayerState();
}

class _BrowserOAuthPopupLayerState extends State<BrowserOAuthPopupLayer> {
  bool _loading = true;
  bool _sawAllowedNavigation = false;
  Timer? _abandonTimeout;

  URLRequest get _initialRequest => widget.initialRequest.url != null
      ? widget.initialRequest
      : URLRequest(url: WebUri('about:blank'));

  @override
  void initState() {
    super.initState();
    _abandonTimeout = Timer(const Duration(minutes: 3), () {
      debugPrint('[NanoBrowser] popup: timeout de 3 min, se cierra.');
      if (mounted) widget.onPopupClosed();
    });
  }

  @override
  void dispose() {
    _abandonTimeout?.cancel();
    super.dispose();
  }

  /// El popup federado valida navegación segura en el WebView.
  Future<NavigationActionPolicy> _guardNavigation(
    InAppWebViewController controller,
    NavigationAction action,
  ) async {
    final uri = action.request.url?.uriValue;
    if (uri == null) return NavigationActionPolicy.CANCEL;

    final isAppLink =
        TikTokWebPolicy.isTikTokAppScheme(uri) ||
        TikTokWebPolicy.isTikTokIntent(uri) ||
        BrowserNavigationPolicy.classifyUri(uri) ==
            NavigationTargetType.externalApp;

    final allowed = BrowserSecurityFirewall.isPopupNavigationAllowed(uri);
    debugPrint(
      '[NanoBrowser] popup navigation=${allowed ? 'ALLOWED' : 'CANCELED'} '
      'url=${uri.toString()}',
    );

    if (!allowed && (isAppLink || !_sawAllowedNavigation)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onPopupClosed();
      });
      return NavigationActionPolicy.CANCEL;
    }
    if (allowed) _sawAllowedNavigation = true;
    return allowed
        ? NavigationActionPolicy.ALLOW
        : NavigationActionPolicy.CANCEL;
  }

  /// Conserva el flujo OAuth y delega el WebView con filtrado al motor preparado.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.black54,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 560,
                maxHeight: MediaQuery.sizeOf(context).height * 0.82,
              ),
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.78,
                child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      color: scheme.surface,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.lock_outline,
                            size: 18,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Inicio de sesión seguro',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Cerrar',
                            icon: const Icon(Icons.close),
                            onPressed: widget.onPopupClosed,
                          ),
                        ],
                      ),
                    ),
                    if (_loading) const LinearProgressIndicator(minHeight: 2),
                    Expanded(
                      child: BrowserOAuthProtectedWebView(
                        windowId: widget.windowId,
                        initialRequest: _initialRequest,
                        onLoadStart: (_, __) {
                          if (!_loading && mounted) {
                            setState(() => _loading = true);
                          }
                        },
                        onLoadStop: (ctrl, url) {
                          if (mounted) setState(() => _loading = false);
                          unawaited(
                            BrowserGoogleWebSession.syncFromController(
                              ctrl,
                              url: url,
                            ),
                          );
                        },
                        onNavigate: _guardNavigation,
                        onError: (_, request, error) {
                          debugPrint(
                            '[NanoBrowser] popup error=${error.description} '
                            'url=${request.url}',
                          );
                        },
                        onClose: (_) {
                          debugPrint(
                            '[NanoBrowser] popup closed por la página.',
                          );
                          // `onLoadStop` ya sincronizó cookies mientras el canal seguía vivo;
                          // consultar `ctrl.getUrl()` aquí causaba MissingPluginException al desmontar.
                          widget.onPopupCompleted();
                        },
                      ),
                    ),
                  ],
                ),
              ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
