import 'dart:collection';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../domain/browser_shield_user_scripts.dart';
import '../../infrastructure/browser_scripts.dart';
import 'browser_web_identity_coordinator.dart';

/// Prepara scripts iniciales sin alterar el orden de identidad, escudos y audio.
abstract final class BrowserWebViewInitialScripts {
  /// Comparte defensas con la sincronización y conserva la identidad existente.
  static UnmodifiableListView<UserScript> build({
    required bool shield,
    required bool fingerprint,
    required bool dataSaver,
    required bool desktop,
    required bool adaptiveDesktop,
    required bool forceMobile,
  }) => UnmodifiableListView([
    if (shield)
      ...BrowserShieldUserScripts.build(
        antiFingerprinting: fingerprint,
        dataSaver: dataSaver,
      ),
    if (desktop && !adaptiveDesktop)
      BrowserWebIdentityCoordinator.viewportScript,
    if (adaptiveDesktop)
      BrowserWebIdentityCoordinator.adaptiveDesktopViewportScript,
    if (forceMobile) BrowserWebIdentityCoordinator.mobileViewportScript,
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
