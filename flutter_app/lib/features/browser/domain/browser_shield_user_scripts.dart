import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'browser_privacy_shield_rules.dart';

/// Mantiene el mismo orden y grupo de scripts al crear y sincronizar WebViews.
abstract final class BrowserShieldUserScripts {
  /// Prepara defensas en el mundo de la página antes de ejecutar su JavaScript.
  static List<UserScript> build({
    required bool antiFingerprinting,
    required bool dataSaver,
  }) => [
    UserScript(
      groupName: BrowserPrivacyShieldRules.shieldScriptGroup,
      source: BrowserPrivacyShieldRules.buildShieldScript(
        antiFingerprinting: antiFingerprinting,
        dataSaver: dataSaver,
      ),
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
      forMainFrameOnly: false,
    ),
    // WebKit filtra las peticiones publicitarias en la capa nativa.
    if (!Platform.isIOS)
      UserScript(
        groupName: BrowserPrivacyShieldRules.networkInterceptorScriptGroup,
        source: BrowserPrivacyShieldRules.networkInterceptorScript,
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        forMainFrameOnly: false,
      ),
    UserScript(
      groupName: BrowserPrivacyShieldRules.youtubeSkipperScriptGroup,
      source: BrowserPrivacyShieldRules.buildYouTubeAdSkipperScript(
        dataSaver: dataSaver,
        rewritePlayerData: !Platform.isIOS,
      ),
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
      forMainFrameOnly: false,
    ),
  ];
}
