// browser_web_identity_platform.part.dart — Adaptación nativa de identidad por plataforma.
//
// QUÉ HACE:
// Aplica el cambio de User-Agent y content mode según el motor subyacente:
// WebKit (iOS/macOS), Chromium Desktop (Windows WebView2 / Linux) o puente Android.
//
// CÓMO FUNCIONA:
// En escritorio actualiza `userAgent` y `preferredContentMode` vía `controller.setSettings`
// sin depender del MethodChannel Android; en iOS usa WebKit y en Android usa Client Hints.
//
// POR QUÉ EXISTE:
// Permite alternar Desktop/Mobile en Windows Desktop sin fallos silenciosos (< 199 líneas).

part of 'browser_web_identity_coordinator.dart';

extension _BrowserWebIdentityPlatform on BrowserWebIdentityCoordinator {
  /// Aplica identidad nativa según plataforma sin abortar en escritorio por ausencia del puente Android.
  Future<bool> _applyNativeIdentity(
    InAppWebViewController controller, {
    required String url,
    required bool desktop,
  }) async {
    if (BrowserWebkitBridge.required) {
      return _applyWebKitMode(controller, desktop);
    }
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      return _applyDesktopSettings(controller, desktop);
    }
    final nativeApplied = await _bridge.setDesktopIdentity(
      controller,
      enabled: desktop,
      forceMobileLayout: usesDeviceWidth(url),
    );
    if (nativeApplied) return true;
    // Respaldo si el mapa keepAlive nativo aún no registró el viewId.
    return _applyDesktopSettings(controller, desktop);
  }

  /// Actualiza el User-Agent en WebView2/Linux preservando el resto de ajustes activos.
  Future<bool> _applyDesktopSettings(
    InAppWebViewController controller,
    bool desktop,
  ) async {
    final settings = await controller.getSettings();
    if (settings == null || !isAlive()) return false;
    settings.userAgent = desktop
        ? BrowserScripts.desktopUserAgent
        : BrowserOAuthHelper.safeMobileUserAgent;
    settings.preferredContentMode = desktop
        ? UserPreferredContentMode.DESKTOP
        : UserPreferredContentMode.MOBILE;
    await controller.setSettings(
      settings: BrowserShieldSettingsPatch(settings),
    );
    return true;
  }

  /// Cambia identidad y User-Agent en WebKit (iPhone/iPad) sin tocar listas de bloqueo.
  Future<bool> _applyWebKitMode(
    InAppWebViewController controller,
    bool desktop,
  ) async {
    final settings = await controller.getSettings();
    if (settings == null || !isAlive()) return false;
    settings.preferredContentMode = desktop
        ? UserPreferredContentMode.DESKTOP
        : UserPreferredContentMode.MOBILE;
    settings.userAgent = desktop
        ? BrowserScripts.iosDesktopUserAgent
        : BrowserOAuthHelper.safeMobileIosUserAgent;
    await controller.setSettings(
      settings: BrowserShieldSettingsPatch(settings),
    );
    return true;
  }
}
