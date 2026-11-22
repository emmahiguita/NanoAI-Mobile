// QUÉ: Gestión de ventanas emergentes (popups) OAuth para la instancia de WebView.
// CÓMO: Evalúa URLs con BrowserSecurityFirewall y controla el ciclo de vida de la capa de login.
// POR QUÉ: Extraído de SingleBrowserInstanceWidget para modularizar responsabilidades (< 85 líneas).

part of 'single_browser_instance_widget.dart';

/// Popup OAuth activo para esta instancia de pestaña. Solo uno a la vez.
class _PendingPopup {
  const _PendingPopup({required this.action});

  final CreateWindowAction action;
}

extension _BrowserInstancePopups on _SingleBrowserInstanceWidgetState {
  /// Decide si un `window.open` del WebView puede materializarse como popup.
  ///
  /// Solo proveedores OAuth federados (y popups en blanco con gesto, que usa
  /// Google Identity Services) pasan el firewall; todo lo demás se niega.
  /// Para conservar el comportamiento legado de `target=_blank` en enlaces
  /// normales, prepara el destino antes de cargarlo en el marco principal.
  Future<bool?> _handleCreateWindow(
    InAppWebViewController controller,
    CreateWindowAction action,
  ) async {
    if (!mounted) return false;
    final uri = action.request.url?.uriValue;
    final site = Uri.tryParse(widget.tab.url);
    final userGesture = action.hasGesture ??
        (BrowserWebkitBridge.required &&
            action.navigationType == NavigationType.LINK_ACTIVATED);
    final evaluation = BrowserSecurityFirewall.evaluatePopupUri(
      uri,
      hasUserGesture: userGesture,
      sourceHost: site?.host,
    );

    debugPrint(
      '[NanoBrowser] popup=${evaluation.isAllowed ? 'ALLOWED' : 'DENIED'} '
      'host=${uri?.host ?? 'null'} reason=${evaluation.reason ?? evaluation.code.code}',
    );

    if (!evaluation.isAllowed) {
      if (!userGesture || uri == null) {
        return false;
      }
      final shield = ref.read(browserPrivacyShieldProvider);
      if (shield.shieldEnabled &&
          BrowserPrivacyShieldRules.shouldBlockUrl(
            uri,
            pageHost: site?.host,
            allowlistedHosts: shield.allowlistedHosts,
          )) {
        ref
            .read(browserPrivacyShieldProvider.notifier)
            .recordBlocked(widget.tab.id);
        return false;
      }
      if (BrowserSecurityFirewall.evaluateUri(uri).isAllowed &&
          BrowserNavigationPolicy.classifyUri(uri) ==
              NavigationTargetType.web) {
        final cleanUri = BrowserNavigationPrivacy.prepare(
          uri,
          shield,
          source: site,
        );
        controller.loadUrl(
          urlRequest: URLRequest(url: WebUri(cleanUri.toString())),
        );
      }
      return false;
    }

    if (!mounted || _pendingPopup != null) return false;

    setState(() {
      _pendingPopup = _PendingPopup(action: action);
    });
    return true;
  }

  void _offerGoogleSignIn() {
    if (!mounted) return;
    BrowserSystemSessionNotice.offerSite(context, Uri.tryParse(widget.tab.url));
  }

  /// El popup terminó (`window.close()` o cierre manual del usuario).
  ///
  /// [completedByPage] indica que la página cerró el popup tras completar el
  /// login; entonces se recarga el marco principal para que aplique la sesión.
  void _onPopupClosed({bool completedByPage = false}) {
    debugPrint(
      '[NanoBrowser] popup layer retirada (completado=$completedByPage).',
    );
    final controller = _registry.controllerFor(widget.tab.id);
    if (completedByPage && controller != null) {
      controller.reload();
    }
    if (!mounted) return;
    setState(() => _pendingPopup = null);
  }
}
