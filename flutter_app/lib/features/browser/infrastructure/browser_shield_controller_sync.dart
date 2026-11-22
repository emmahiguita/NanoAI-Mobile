import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:nanoai/core/platform/browser_web_compatibility_bridge.dart';

import '../domain/browser_data_saver_script.dart';
import '../domain/browser_ephemeral_storage_script.dart';
import '../domain/browser_fingerprint_guard_script.dart';
import '../domain/browser_navigation_policy.dart';
import '../domain/browser_privacy_shield_rules.dart';
import '../domain/browser_privacy_shield_state.dart';
import '../domain/browser_scheme_origin_trust.dart';
import '../domain/browser_scriptlets_engine.dart';
import '../domain/browser_shield_user_scripts.dart';
import '../domain/browser_thermal_saver_script.dart';
import 'browser_shield_settings_patch.dart';
import 'browser_webkit_bridge.dart';

typedef _ShieldOptions = ({
  bool enabled,
  bool cookies,
  bool fingerprint,
  bool strict,
  bool cookieBanners,
  String profileId,
  bool dataSaver,
  bool audioOnlyMusic,
  bool thermalEco,
  bool batteryGuard,
  bool images,
  List<ContentBlocker> blockers,
});

/// Serializa cambios por controlador y refuerza cookies, farbling y scriptlets en Android.
abstract final class BrowserShieldControllerSync {
  static final _pending = Expando<Future<void>>();
  static final _applied = Expando<_ShieldOptions>();
  static const _compatibility = BrowserWebCompatibilityBridge();

  static Future<void> sync(
    InAppWebViewController? controller, {
    required String url,
    required bool effectiveShield,
    required bool blockThirdPartyCookies,
    required bool antiFingerprinting,
    required bool dataSaver,
    bool audioOnlyMusic = false,
    bool thermalEco = false,
    bool batteryGuard = true,
    required bool blockImages,
    bool blockCookieBanners = true,
    BrowserShieldLevel shieldLevel = BrowserShieldLevel.standard,
    Set<String> cookieExceptionHosts = const {},
    String profileId = 'default',
  }) async {
    if (controller == null) return;
    final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
    final strict = shieldLevel == BrowserShieldLevel.strict;
    final options = (
      enabled: effectiveShield,
      cookies: allowsThirdPartyCookies(
        host,
        block: blockThirdPartyCookies,
        level: shieldLevel,
        cookieExceptions: cookieExceptionHosts,
      ),
      fingerprint: antiFingerprinting || strict,
      strict: strict,
      cookieBanners: blockCookieBanners,
      profileId: profileId,
      dataSaver: dataSaver,
      audioOnlyMusic: audioOnlyMusic,
      thermalEco: thermalEco,
      batteryGuard: batteryGuard,
      images: blockImages,
      blockers: BrowserPrivacyShieldRules.nativeContentBlockers,
    );
    final previous = _pending[controller] ?? Future<void>.value();
    final operation = previous.then((_) async {
      if (_applied[controller] == options) return;
      try {
        await _apply(controller, options);
        _applied[controller] = options;
      } catch (error) {
        debugPrint('Nano AdBlock: sincronización pendiente ($error).');
      }
    });
    _pending[controller] = operation;
    await operation;
    if (identical(_pending[controller], operation)) _pending[controller] = null;
  }

  /// Determina si se permiten cookies de terceros según el nivel de escudo.
  static bool allowsThirdPartyCookies(
    String host, {
    required bool block,
    BrowserShieldLevel level = BrowserShieldLevel.standard,
    Set<String> cookieExceptions = const {},
  }) {
    if (level == BrowserShieldLevel.strict) return false;
    if (!block) return true;
    final normalized = host.trim().toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    if (level == BrowserShieldLevel.compatibility &&
        normalized.isNotEmpty &&
        cookieExceptions.contains(normalized)) {
      return true;
    }
    return BrowserNavigationPolicy.isOAuthProviderHost(host) ||
        BrowserSchemeOriginTrust.isAuthCapableHost(host) ||
        host == 'whatsapp.com' ||
        host.endsWith('.whatsapp.com') ||
        host == 'youtube.com' ||
        host.endsWith('.youtube.com');
  }

  /// Conserva opciones del WebView, refuerza CookieManager nativo y actualiza scripts.
  static Future<void> _apply(
    InAppWebViewController controller,
    _ShieldOptions options,
  ) async {
    final current = await controller.getSettings() ?? InAppWebViewSettings();
    if (BrowserWebkitBridge.required) {
      await BrowserWebkitBridge.bind(controller, enabled: options.enabled);
    } else {
      current.contentBlockers = const [];
    }
    current.thirdPartyCookiesEnabled = options.cookies;
    // Conserva la revalidación HTTP de páginas, APIs y descargas autenticadas.
    current.cacheMode = CacheMode.LOAD_DEFAULT;
    current.mediaPlaybackRequiresUserGesture = false;
    current.blockNetworkImage = options.images;
    current.loadsImagesAutomatically = !options.images;
    await controller.setSettings(
      settings: BrowserWebkitBridge.required
          ? BrowserShieldSettingsPatch(current)
          : current,
    );
    if (!BrowserWebkitBridge.required) {
      await _compatibility.setThirdPartyCookies(
        controller,
        allow: options.cookies,
      );
    }
    for (final group in [
      BrowserPrivacyShieldRules.shieldScriptGroup,
      BrowserFingerprintGuardScript.scriptGroup,
      BrowserEphemeralStorageScript.scriptGroup,
      BrowserScriptletsEngine.scriptGroup,
      BrowserDataSaverScript.scriptGroup,
      BrowserThermalSaverScript.scriptGroup,
      BrowserPrivacyShieldRules.youtubeSkipperScriptGroup,
      BrowserPrivacyShieldRules.networkInterceptorScriptGroup,
    ]) {
      await controller.removeUserScriptsByGroupName(groupName: group);
    }
    if (options.enabled ||
        options.dataSaver ||
        options.audioOnlyMusic ||
        options.thermalEco) {
      for (final script in BrowserShieldUserScripts.build(
        shieldEnabled: options.enabled,
        antiFingerprinting: options.fingerprint,
        dataSaver: options.dataSaver,
        audioOnlyMusic: options.audioOnlyMusic,
        thermalEco: options.thermalEco,
        batteryGuard: options.batteryGuard,
        profileId: options.profileId,
        strictMode: options.strict,
        blockCookieBanners: options.cookieBanners,
        ephemeralThirdPartyStorage: !options.cookies || options.strict,
      )) {
        await controller.addUserScript(userScript: script);
      }
    }
  }
}
