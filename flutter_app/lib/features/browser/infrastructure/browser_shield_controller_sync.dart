import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../domain/browser_navigation_policy.dart';
import '../domain/browser_privacy_shield_rules.dart';
import '../domain/browser_shield_user_scripts.dart';
import 'browser_shield_settings_patch.dart';
import 'browser_webkit_bridge.dart';

typedef _ShieldOptions = ({
  bool enabled,
  bool cookies,
  bool fingerprint,
  bool dataSaver,
  bool images,
  List<ContentBlocker> blockers,
});

/// Serializa cambios por controlador y evita recompilar filtros WebKit en cada URL.
abstract final class BrowserShieldControllerSync {
  static final _pending = Expando<Future<void>>();
  static final _applied = Expando<_ShieldOptions>();

  /// Publica una configuración coherente; una actualización fallida se reintenta
  /// en la próxima sincronización sin marcarla como aplicada.
  static Future<void> sync(
    InAppWebViewController? controller, {
    required String url,
    required bool effectiveShield,
    required bool blockThirdPartyCookies,
    required bool antiFingerprinting,
    required bool dataSaver,
    required bool blockImages,
  }) async {
    if (controller == null) return;
    final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
    final federated =
        BrowserNavigationPolicy.isOAuthProviderHost(host) ||
        host == 'whatsapp.com' ||
        host.endsWith('.whatsapp.com') ||
        host == 'youtube.com' ||
        host.endsWith('.youtube.com');
    final options = (
      enabled: effectiveShield,
      cookies: federated || !blockThirdPartyCookies,
      fingerprint: antiFingerprinting,
      dataSaver: dataSaver,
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

  /// Conserva opciones del WebView y sustituye scripts por grupo sin duplicarlos.
  static Future<void> _apply(
    InAppWebViewController controller,
    _ShieldOptions options,
  ) async {
    final current = await controller.getSettings() ?? InAppWebViewSettings();
    if (BrowserWebkitBridge.required) {
      await BrowserWebkitBridge.bind(controller, enabled: options.enabled);
    } else {
      current.contentBlockers = options.enabled ? options.blockers : const [];
    }
    current.thirdPartyCookiesEnabled = options.cookies;
    current.cacheMode = options.dataSaver
        ? CacheMode.LOAD_CACHE_ELSE_NETWORK
        : CacheMode.LOAD_DEFAULT;
    current.mediaPlaybackRequiresUserGesture = false;
    current.blockNetworkImage = options.images;
    current.loadsImagesAutomatically = !options.images;
    await controller.setSettings(
      settings: BrowserWebkitBridge.required
          ? BrowserShieldSettingsPatch(current)
          : current,
    );
    for (final group in [
      BrowserPrivacyShieldRules.shieldScriptGroup,
      BrowserPrivacyShieldRules.youtubeSkipperScriptGroup,
      BrowserPrivacyShieldRules.networkInterceptorScriptGroup,
    ]) {
      await controller.removeUserScriptsByGroupName(groupName: group);
    }
    if (options.enabled) {
      for (final script in BrowserShieldUserScripts.build(
        antiFingerprinting: options.fingerprint,
        dataSaver: options.dataSaver,
      )) {
        await controller.addUserScript(userScript: script);
      }
    }
  }
}
