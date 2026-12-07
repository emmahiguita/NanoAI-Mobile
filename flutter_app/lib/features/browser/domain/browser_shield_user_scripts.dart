import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'browser_adblock_network_interceptor.dart';
import 'browser_data_saver_script.dart';
import 'browser_ephemeral_storage_script.dart';
import 'browser_fingerprint_guard_script.dart';
import 'browser_privacy_shield_rules.dart';
import 'browser_scriptlets_engine.dart';
import 'browser_social_adblock_script.dart';
import 'browser_thermal_saver_script.dart';
import '../infrastructure/browser_youtube_music_mode_script.dart';

/// Mantiene el mismo orden y grupo de scripts al crear y sincronizar WebViews;
/// desacopla ahorro de datos, Solo Audio y guardia térmica de [shieldEnabled].
abstract final class BrowserShieldUserScripts {
  static List<UserScript> build({
    bool shieldEnabled = true,
    required bool antiFingerprinting,
    required bool dataSaver,
    bool audioOnlyMusic = false,
    bool thermalEco = false,
    bool batteryGuard = true,
    String profileId = 'default',
    bool strictMode = false,
    bool blockCookieBanners = true,
    bool ephemeralThirdPartyStorage = true,
  }) => [
    if (shieldEnabled)
      UserScript(
        groupName: BrowserPrivacyShieldRules.shieldScriptGroup,
        source: BrowserPrivacyShieldRules.buildShieldScript(
          antiFingerprinting: antiFingerprinting,
          dataSaver: dataSaver,
        ),
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        forMainFrameOnly: false,
      ),
    if (shieldEnabled && (antiFingerprinting || strictMode))
      UserScript(
        groupName: BrowserFingerprintGuardScript.scriptGroup,
        source: BrowserFingerprintGuardScript.build(
          profileId: profileId,
          strictMode: strictMode,
        ),
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        forMainFrameOnly: false,
      ),
    if (shieldEnabled && (ephemeralThirdPartyStorage || strictMode))
      UserScript(
        groupName: BrowserEphemeralStorageScript.scriptGroup,
        source: BrowserEphemeralStorageScript.build(strictMode: strictMode),
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        forMainFrameOnly: false,
      ),
    if (shieldEnabled)
      UserScript(
        groupName: BrowserScriptletsEngine.scriptGroup,
        source: BrowserScriptletsEngine.build(
          blockCookieBanners: blockCookieBanners,
        ),
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        forMainFrameOnly: false,
      ),
    if (dataSaver || audioOnlyMusic)
      UserScript(
        groupName: BrowserDataSaverScript.scriptGroup,
        source: BrowserDataSaverScript.build(
          dataSaver: dataSaver,
          audioOnlyMusic: audioOnlyMusic,
        ),
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        forMainFrameOnly: false,
      ),
    if (thermalEco || (batteryGuard && (dataSaver || audioOnlyMusic)))
      UserScript(
        groupName: BrowserThermalSaverScript.scriptGroup,
        source: BrowserThermalSaverScript.build(
          thermalEco: thermalEco,
          audioOnlyMusic: audioOnlyMusic,
          batteryGuard: batteryGuard,
        ),
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        forMainFrameOnly: false,
      ),
    if (audioOnlyMusic)
      UserScript(
        groupName: 'nano_yt_music_mode',
        source: BrowserYouTubeMusicModeScript.setEnabledScript(true),
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        forMainFrameOnly: true,
      ),
    // WebKit filtra las peticiones publicitarias en la capa nativa.
    if (!Platform.isIOS && (shieldEnabled || audioOnlyMusic))
      UserScript(
        groupName: BrowserPrivacyShieldRules.networkInterceptorScriptGroup,
        source: BrowserAdblockNetworkInterceptor.buildScript(
          blockAds: shieldEnabled,
          musicAudioEco: audioOnlyMusic,
          dataSaver: dataSaver,
        ),
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        forMainFrameOnly: false,
      ),
    if (shieldEnabled)
      UserScript(
        groupName: BrowserPrivacyShieldRules.youtubeSkipperScriptGroup,
        source: BrowserPrivacyShieldRules.buildYouTubeAdSkipperScript(
          rewritePlayerData: !Platform.isIOS,
        ),
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        forMainFrameOnly: false,
      ),
    if (shieldEnabled)
      UserScript(
        groupName: BrowserSocialAdblockScript.scriptGroup,
        source: BrowserSocialAdblockScript.build(),
        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
        forMainFrameOnly: true,
      ),
  ];
}
