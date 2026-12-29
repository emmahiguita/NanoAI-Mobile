import 'dart:collection';
import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../domain/browser_shield_user_scripts.dart';
import '../../infrastructure/browser_scripts.dart';
import '../../infrastructure/browser_webkit_bridge.dart';
import 'browser_web_identity_coordinator.dart';

/// Prepara scripts iniciales sin alterar el orden de identidad, escudos, ahorro y audio.
/// La sonda DevTools se inyecta bajo demanda al abrir el inspector para no frenar páginas.
abstract final class BrowserWebViewInitialScripts {
  /// Comparte defensas con la sincronización; el ahorro de datos/térmico funciona
  /// incluso cuando Escudos está pausado en el sitio.
  static UnmodifiableListView<UserScript> build({
    required bool shield,
    required bool fingerprint,
    required bool dataSaver,
    bool audioOnlyMusic = false,
    bool thermalEco = false,
    bool batteryGuard = true,
    required bool desktop,
    required bool adaptiveDesktop,
    required bool forceMobile,
    String profileId = 'default',
    bool strictMode = false,
    bool blockCookieBanners = true,
    bool ephemeralThirdPartyStorage = true,
  }) => UnmodifiableListView([
    if (shield || dataSaver || audioOnlyMusic || thermalEco)
      ...BrowserShieldUserScripts.build(
        shieldEnabled: shield,
        antiFingerprinting: fingerprint,
        dataSaver: dataSaver,
        audioOnlyMusic: audioOnlyMusic,
        thermalEco: thermalEco,
        batteryGuard: batteryGuard,
        profileId: profileId,
        strictMode: strictMode,
        blockCookieBanners: blockCookieBanners,
        ephemeralThirdPartyStorage: ephemeralThirdPartyStorage,
      ),
    if (desktop &&
        !adaptiveDesktop &&
        !(Platform.isWindows || Platform.isMacOS || Platform.isLinux))
      BrowserWebIdentityCoordinator.viewportScript,
    if (adaptiveDesktop)
      BrowserWebIdentityCoordinator.adaptiveDesktopViewportScript,
    if (forceMobile ||
        (BrowserWebkitBridge.required && !desktop && !adaptiveDesktop))
      BrowserWebIdentityCoordinator.mobileViewportScript,
    UserScript(
      source: BrowserScripts.pinchZoomEngineScript,
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_END,
    ),
    UserScript(
      source: BrowserScripts.credentialManagerScript,
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_END,
    ),
    UserScript(
      source: BrowserScripts.audioServiceSyncScript,
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
    ),
  ]);
}
