part of 'browser_webview_navigation_guard.dart';

/// Extensión de escudos de privacidad (bloqueo de anuncios/rastreadores,
/// limpieza de parámetros `utm_*`/`fbclid`, HTTPS-First con sondeo TLS e intersticial,
/// y guardia de descargas).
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
      _ref.read(browserPrivacyShieldProvider.notifier).recordBlocked(tabId);
      _reportBlockedToDevTools(uri, action.request.method ?? 'GET', 'Escudo Nano');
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

    // 2. Registrar hosts HTTPS confirmados en HttpsCapabilityCache
    if (uri.scheme.toLowerCase() == 'https' && uri.host.isNotEmpty) {
      unawaited(BrowserHttpsFirstGuard.instance.markSupported(uri.host));
    }

    // 3. Limpieza de parámetros de rastreo y HTTPS-First real en GET principal.
    // Reescribir un formulario POST perdería su cuerpo y cambiaría la operación.
    if (action.isForMainFrame &&
        (action.request.method ?? 'GET').toUpperCase() == 'GET' &&
        action.navigationType != NavigationType.BACK_FORWARD &&
        action.navigationType != NavigationType.RELOAD) {
      final prepared = BrowserNavigationPrivacy.prepare(
        uri,
        shieldState,
        source: currentSite,
      );
      if (prepared.scheme.toLowerCase() == 'http' &&
          shieldState.httpsUpgradeEnabled) {
        final probe = await BrowserHttpsFirstGuard.instance
            .evaluateHttpNavigation(
              prepared,
              httpsUpgradeEnabled: shieldState.httpsUpgradeEnabled,
              approvedHttpHosts: shieldState.httpFallbackHosts,
            );
        if (!isAlive()) return NavigationActionPolicy.CANCEL;
        if (probe.decision == HttpsUpgradeDecisionType.upgradeToHttps) {
          await _redirectMainFrame(controller, uri, probe.targetUri, action);
          return NavigationActionPolicy.CANCEL;
        }
        if (probe.decision == HttpsUpgradeDecisionType.showInterstitial) {
          final allowInsecure = await BrowserHttpsInterstitialDialog.show(
            context: _dialogs.context(),
            uri: prepared,
            reason: probe.reason,
          );
          if (!isAlive() || !allowInsecure) {
            return NavigationActionPolicy.CANCEL;
          }
          _ref
              .read(browserPrivacyShieldProvider.notifier)
              .markHttpFallbackHost(prepared.host);
          if (prepared.toString() != uri.toString()) {
            await _redirectMainFrame(controller, uri, prepared, action);
            return NavigationActionPolicy.CANCEL;
          }
          return null;
        }
      }
      if (prepared.toString() != uri.toString()) {
        await _redirectMainFrame(controller, uri, prepared, action);
        return NavigationActionPolicy.CANCEL;
      }
    }
    return null;
  }

  /// Redirige la navegación principal preservando cabeceras solo en el mismo origen.
  Future<void> _redirectMainFrame(
    InAppWebViewController controller,
    Uri original,
    Uri target,
    NavigationAction action,
  ) => controller.loadUrl(
    urlRequest: URLRequest(
      url: WebUri(target.toString()),
      method: action.request.method,
      headers: target.origin == original.origin ? action.request.headers : null,
    ),
  );

  /// Valida descargas (`http`, `https`, `blob` y `data`) contra el firewall y Escudos Nano.
  Future<void> _handleDownloadStart(
    InAppWebViewController controller,
    DownloadStartRequest request,
  ) async {
    final registry = _ref.read(browserWebViewRegistryProvider);
    bool isCurrent() => isAlive() &&
        identical(registry.controllerFor(tabId), controller);
    if (!isCurrent()) return;
    final uri = request.url.uriValue;
    final scheme = uri.scheme.toLowerCase();
    final isInlineDownload = scheme == 'blob' || scheme == 'data';
    if (!isInlineDownload) {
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
        _ref.read(browserPrivacyShieldProvider.notifier).recordBlocked(tabId);
        return;
      }
    }
    if (scheme == 'https' || scheme == 'http' || isInlineDownload) {
      if (_downloadInProgress) return;
      _downloadInProgress = true;
      try {
        final page = (await controller.getUrl())?.uriValue;
        if (!isCurrent()) return;
        final tab = _ref.read(browserTabProvider).tabs
            .where((candidate) => candidate.id == tabId).firstOrNull;
        if (tab == null) return;
        await BrowserDownloadPrompt.show(
          context: _dialogs.context(),
          ref: _ref,
          controller: controller,
          request: request,
          page: page,
          useBrowserCookies: !tab.hasIsolatedProfile,
          isAlive: isCurrent,
          allows: (target) {
            if (!isCurrent() ||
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
