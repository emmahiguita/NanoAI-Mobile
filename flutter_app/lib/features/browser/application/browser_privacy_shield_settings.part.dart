part of 'browser_privacy_shield_notifier.dart';

/// Traduce las preferencias persistidas a opciones del controlador y su perfil.
mixin _ShieldControllerSettings on StateNotifier<BrowserPrivacyShieldState> {
  /// Sincroniza en caliente escudos, ahorro real, modo música, guardia térmica y cookies.
  Future<void> syncController(
    InAppWebViewController? controller,
    String url, {
    String profileId = 'default',
    bool? thermalEco,
    bool? batteryGuard,
  }) => BrowserWebViewSettingsFactory.syncShieldOnController(
    controller,
    url: url,
    effectiveShield: state.isEffectiveForUrl(url),
    blockThirdPartyCookies: state.blockThirdPartyCookies,
    antiFingerprinting: state.antiFingerprintingEnabled,
    blockCookieBanners: state.blockCookieBanners,
    dataSaver: state.dataSaverEnabled || BrowserNetworkPolicyGuard.currentMetered,
    audioOnlyMusic: state.audioOnlyMusicEnabled,
    thermalEco: thermalEco ?? BrowserThermalGuardNotifier.currentThermalEco,
    batteryGuard: batteryGuard ?? BrowserThermalGuardNotifier.currentBatteryGuard,
    blockImages: state.blockImagesOnCellular,
    shieldLevel: state.shieldLevel,
    cookieExceptionHosts: state.cookieExceptionHosts,
    profileId: profileId,
  );
}
