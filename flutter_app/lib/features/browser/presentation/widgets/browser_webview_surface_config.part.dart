part of 'browser_webview_surface.dart';

/// Prepara configuración inicial y scripts de privacidad/ahorro/térmica de la vista WebView.
({
  URLRequest? initialRequest,
  InAppWebViewSettings initialSettings,
  UnmodifiableListView<UserScript> initialScripts,
}) _buildSurfaceConfig({
  required WidgetRef ref,
  required BrowserTabModel tab,
  required BrowserWebIdentityCoordinator identity,
  required bool initialized,
  required bool prepareInitial,
  required bool hasCreateWindow,
}) {
  final shieldState = ref.watch(
    browserPrivacyShieldProvider.select(
      (s) => (
        effective: s.isEffectiveForUrl(tab.url),
        block3pCookies: s.blockThirdPartyCookies,
        shieldLevel: s.shieldLevel,
        cookieExceptions: s.cookieExceptionHosts,
        antiFp: s.antiFingerprintingEnabled,
        cookieBanners: s.blockCookieBanners,
        dataSaver: s.dataSaverEnabled,
        audioOnlyMusic: s.audioOnlyMusicEnabled,
        blockImages: s.blockImagesOnCellular,
      ),
    ),
  );
  final thermal = ref.watch(
    browserThermalGuardProvider.select(
      (t) => (eco: t.isThermalEco, guard: t.autoBatteryThermalGuardEnabled),
    ),
  );
  final isMetered = ref.watch(
    browserNetworkPolicyProvider.select((n) => n.isMetered),
  );
  final desktop = identity.usesDesktop(tab.url);
  final forceMobile = identity.requiresMobile(tab.url);
  final adaptiveDesktop = identity.usesAdaptiveDesktop(tab.url);
  final deviceWidth = identity.usesDeviceWidth(tab.url);
  final host = Uri.tryParse(tab.url)?.host.toLowerCase() ?? '';
  final allow3pCookies = BrowserShieldControllerSync.allowsThirdPartyCookies(
    host,
    block: shieldState.block3pCookies,
    level: shieldState.shieldLevel,
    cookieExceptions: shieldState.cookieExceptions,
  );
  final skipInitialReq = prepareInitial ||
      initialized ||
      BrowserWebkitBridge.required ||
      tab.hasIsolatedProfile;

  return (
    initialRequest: skipInitialReq
        ? null
        : URLRequest(
            url: WebUri(
              BrowserNavigationPrivacy.prepareAddress(
                tab.url,
                ref.read(browserPrivacyShieldProvider),
              ),
            ),
          ),
    initialSettings: BrowserSecurityFirewall.createWebViewSettings(
      isDesktopMode: desktop,
      forceMobileLayout: deviceWidth,
      userAgent: desktop
          ? (BrowserWebkitBridge.required
                ? BrowserScripts.iosDesktopUserAgent
                : BrowserScripts.desktopUserAgent)
          : (BrowserSchemeOriginTrust.isAuthCapableHost(host)
              ? BrowserOAuthHelper.safeMobileUserAgent
              : null),
      enableOAuthPopups: hasCreateWindow,
      enableAdBlock: shieldState.effective,
      allowThirdPartyCookies: allow3pCookies,
      dataSaver:
          shieldState.dataSaver ||
          shieldState.audioOnlyMusic ||
          thermal.eco ||
          isMetered,
      blockImages: shieldState.blockImages,
    )
      // Android usa zoom nativo Chromium en Escritorio y zoom CSS en Móvil (miniatura/mosaico).
      ..builtInZoomControls =
          !BrowserPinchZoomEngine.usesCssPinch || (desktop && !deviceWidth)
      ..useShouldInterceptRequest = true
      ..useOnRenderProcessGone = true
      // WebView2 y WebKit soportan aislamiento efímero con `incognito: true`.
      ..incognito =
          (BrowserWebkitBridge.required ||
              Platform.isWindows ||
              Platform.isMacOS ||
              Platform.isLinux) &&
          tab.hasIsolatedProfile,
    initialScripts: BrowserWebViewInitialScripts.build(
      shield: shieldState.effective,
      fingerprint: shieldState.antiFp,
      dataSaver: shieldState.dataSaver || isMetered,
      audioOnlyMusic: shieldState.audioOnlyMusic,
      thermalEco: thermal.eco,
      batteryGuard: thermal.guard,
      desktop: desktop,
      adaptiveDesktop: adaptiveDesktop,
      forceMobile: forceMobile,
      profileId: tab.profileId,
      strictMode: shieldState.shieldLevel == BrowserShieldLevel.strict,
      blockCookieBanners: shieldState.cookieBanners,
      ephemeralThirdPartyStorage: shieldState.block3pCookies ||
          shieldState.shieldLevel == BrowserShieldLevel.strict,
    ),
  );
}
