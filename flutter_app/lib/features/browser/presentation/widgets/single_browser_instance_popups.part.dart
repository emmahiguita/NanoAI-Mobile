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
  /// Cualquier destino http(s) que pase el firewall puede abrirse; el escudo
  /// filtra anuncios antes de crear la ventana. Los popups en blanco sin gesto
  /// ni origen de autenticación siguen bloqueados.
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
      if (_isBlockedPopup(uri, site)) return false;
      if (BrowserSecurityFirewall.evaluateUri(uri).isAllowed &&
          BrowserNavigationPolicy.classifyUri(uri) ==
              NavigationTargetType.web) {
        final shield = ref.read(browserPrivacyShieldProvider);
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

    // Los popups permitidos también pasan por el escudo: evita que un anuncio
    // abra una ventana aunque el firewall ya haya validado el destino.
    if (uri != null && _isBlockedPopup(uri, site)) return false;
    if (!mounted || _pendingPopup != null) return false;

    setState(() {
      _pendingPopup = _PendingPopup(action: action);
    });
    return true;
  }

  /// Consulta el escudo y registra el bloqueo si el popup es publicidad.
  bool _isBlockedPopup(Uri uri, Uri? site) {
    final shield = ref.read(browserPrivacyShieldProvider);
    if (!shield.isEffectiveForUrl(site?.toString())) return false;
    final blocked = BrowserBraveBindings.blocks(
          uri.toString(),
          site?.toString() ?? uri.toString(),
          'document',
          'GET',
        ) ??
        BrowserPrivacyShieldRules.shouldBlockUrl(
          uri,
          pageHost: site?.host,
          allowlistedHosts: shield.allowlistedHosts,
        );
    if (blocked) {
      ref.read(browserPrivacyShieldProvider.notifier).recordBlocked(widget.tab.id);
    }
    return blocked;
  }

  void _offerGoogleSignIn() {
    if (!mounted) return;
    BrowserSystemSessionNotice.offerSite(context, Uri.tryParse(widget.tab.url));
  }

  /// El popup terminó (`window.close()` o cierre manual del usuario).
  ///
  /// Nunca recarga la pestaña padre al cerrarse el popup: las SPAs (X, DeepSeek,
  /// Notion, etc.) reciben el token vía `window.opener.postMessage` y completan
  /// el intercambio de sesión de forma asíncrona; un `reload()` abortaba el login.
  void _onPopupClosed({bool completedByPage = false}) {
    debugPrint(
      '[NanoBrowser] popup layer retirada (completado=$completedByPage).',
    );
    if (!mounted) return;
    setState(() => _pendingPopup = null);
  }
}
