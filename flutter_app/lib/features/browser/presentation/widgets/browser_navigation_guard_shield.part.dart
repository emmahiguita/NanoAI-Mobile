part of 'browser_webview_navigation_guard.dart';

/// Extensión de escudos de privacidad (bloqueo de anuncios/rastreadores,
/// limpieza de parámetros `utm_*`/`fbclid`, upgrade HTTPS y guardia de descargas).
extension _BrowserNavigationGuardShield on BrowserWebViewNavigationGuard {
  /// Aplica las reglas de Nano Privacy Shield antes de permitir una navegación web.
  Future<NavigationActionPolicy?> _applyPrivacyShield(
    InAppWebViewController controller,
    Uri uri,
    Uri? currentSite,
    NavigationAction action,
  ) async {
    final shieldState = _ref.read(browserPrivacyShieldProvider);
    final pageHost = (currentSite ?? uri).host;
    if (BrowserPrivacyShieldRules.isSiteAllowlisted(
      pageHost,
      shieldState.allowlistedHosts,
    )) {
      return null;
    }

    // 1. Bloquear dominios publicitarios, popunders y scripts de rastreo
    if (shieldState.shieldEnabled &&
        BrowserPrivacyShieldRules.shouldBlockUrl(
          uri,
          pageHost: pageHost,
          allowlistedHosts: shieldState.allowlistedHosts,
        )) {
      await _ref
          .read(browserPrivacyShieldProvider.notifier)
          .recordBlocked(tabId);
      _dispatcher.logNavigation(
        navigation: 'SHIELD_AD_TRACKER_BLOCKED',
        scheme: uri.scheme.toLowerCase(),
        origin: pageHost,
        targetType: NavigationTargetType.web,
        userGesture: action.hasGesture ?? false,
        decision: 'BLOCKED_BY_SHIELD',
      );
      return NavigationActionPolicy.CANCEL;
    }

    // Reescribir un formulario perdería su cuerpo y cambiaría la operación.
    if (action.isForMainFrame &&
        (action.request.method ?? 'GET').toUpperCase() == 'GET' &&
        action.navigationType != NavigationType.BACK_FORWARD &&
        action.navigationType != NavigationType.RELOAD) {
      var targetUri = shieldState.antiFingerprintingEnabled
          ? BrowserPrivacyShieldRules.stripTrackingParameters(uri)
          : uri;
      final normalizedTargetHost = BrowserPrivacyShieldNotifier.normalizeHost(
        targetUri.host,
      );
      if (shieldState.httpsUpgradeEnabled &&
          targetUri.scheme.toLowerCase() == 'http' &&
          !shieldState.httpFallbackHosts.contains(normalizedTargetHost) &&
          !BrowserSecurityFirewall.isPrivateOrLoopbackHost(targetUri.host)) {
        targetUri = targetUri.replace(
          scheme: 'https',
          port: targetUri.hasPort && targetUri.port == 80
              ? null
              : targetUri.port,
        );
      }
      if (targetUri.toString() != uri.toString()) {
        await controller.loadUrl(
          urlRequest: URLRequest(
            url: WebUri(targetUri.toString()),
            method: action.request.method,
            headers: targetUri.origin == uri.origin
                ? action.request.headers
                : null,
          ),
        );
        return NavigationActionPolicy.CANCEL;
      }
    }
    return null;
  }

  /// Valida descargas contra el firewall anti-SSRF y esquemas peligrosos.
  Future<void> _handleDownloadStart(
    InAppWebViewController controller,
    DownloadStartRequest request,
  ) async {
    if (!isAlive()) return;
    final uri = request.url.uriValue;
    final eval = BrowserSecurityFirewall.evaluateUri(uri);
    if (!eval.isAllowed) {
      _dialogs.showBlocked(
        url: uri.toString(),
        reason: eval.reason ?? 'Descarga bloqueada por políticas de seguridad.',
      );
      return;
    }
    final shieldState = _ref.read(browserPrivacyShieldProvider);
    if (shieldState.shieldEnabled &&
        BrowserPrivacyShieldRules.shouldBlockUrl(
          uri,
          allowlistedHosts: shieldState.allowlistedHosts,
        )) {
      await _ref
          .read(browserPrivacyShieldProvider.notifier)
          .recordBlocked(tabId);
      return;
    }
    if (BrowserWebkitBridge.required &&
        (uri.scheme == 'https' || uri.scheme == 'http')) {
      if (_downloadInProgress) return;
      _downloadInProgress = true;
      try {
        final page = (await controller.getUrl())?.uriValue;
        if (!isAlive()) return;
        await BrowserDownloadPrompt.show(
          context: _dialogs.context(),
          request: request,
          page: page,
          isAlive: isAlive,
          allows: (target) {
            if (!isAlive() ||
                !BrowserSecurityFirewall.evaluateUri(target).isAllowed) {
              return false;
            }
            final shield = _ref.read(browserPrivacyShieldProvider);
            return !shield.shieldEnabled ||
                !BrowserPrivacyShieldRules.shouldBlockUrl(
                  target,
                  allowlistedHosts: shield.allowlistedHosts,
                );
          },
        );
      } finally {
        _downloadInProgress = false;
      }
      return;
    }
    onExternalPrompt?.call(uri.toString());
  }
}
