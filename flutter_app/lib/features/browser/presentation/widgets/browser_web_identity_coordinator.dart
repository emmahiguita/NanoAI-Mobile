import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../../browser_ai/application/browser_oauth_helper.dart';
import '../../domain/browser_site_profile.dart';
import '../../infrastructure/browser_scripts.dart';
import '../../infrastructure/browser_shield_settings_patch.dart';
import '../../infrastructure/browser_viewport_scripts.dart';
import '../../infrastructure/browser_webkit_bridge.dart';
import 'package:nanoai/core/platform/browser_web_compatibility_bridge.dart';

part 'browser_web_identity_platform.part.dart';

/// Sincroniza la identidad móvil/desktop antes de que salga la petición HTTP.
///
/// Cambia User-Agent y Client Hints como una sola operación, instala el viewport
/// en document-start y recarga solo cuando una preferencia realmente cambia.
class BrowserWebIdentityCoordinator {
  BrowserWebIdentityCoordinator({
    required this.isAlive,
    required this.userDesktopMode,
  });

  static const _viewportGroup = BrowserViewportScripts.viewportGroup;
  final bool Function() isAlive;
  final bool Function() userDesktopMode;
  final BrowserWebCompatibilityBridge _bridge =
      const BrowserWebCompatibilityBridge();
  bool _desktopApplied = false;
  int _revision = 0;

  /// Calcula el modo efectivo sin cambiar la preferencia global del usuario.
  bool usesDesktop(String url) => BrowserSiteProfile.usesDesktop(
    url: url,
    userDesktopMode: userDesktopMode(),
  );

  bool requiresMobile(String url) => BrowserSiteProfile.requiresMobileIdentity(
    url,
    userDesktopMode: userDesktopMode(),
  );

  bool usesAdaptiveDesktop(String url) =>
      BrowserSiteProfile.usesAdaptiveDesktop(
        url: url,
        userDesktopMode: userDesktopMode(),
      );

  bool usesDeviceWidth(String url) => BrowserSiteProfile.usesDeviceWidthLayout(
    url,
    userDesktopMode: userDesktopMode(),
  );

  /// Retrasa perfiles especiales hasta configurar UA y Client Hints nativos.
  ///
  /// TikTok decide su layout en la primera petición. Aplicar el viewport después
  /// de recibir HTML desktop solo encoge la página y deja los controles ilegibles.
  bool mustPrepareInitial(String url, {required bool initialized}) =>
      !initialized && (usesDesktop(url) || requiresMobile(url));

  /// Configura la vista recién creada, alinea host YouTube sin redirección extra e inicia carga.
  Future<void> loadInitial(
    InAppWebViewController controller,
    String url,
  ) async {
    final desktop = usesDesktop(url);
    final target = BrowserSiteProfile.alignYouTubeHost(url, desktop: desktop) ?? url;
    await _apply(controller, url: target, desktop: desktop);
    if (isAlive()) {
      await controller.loadUrl(urlRequest: URLRequest(url: WebUri(target)));
    }
  }

  /// Reemite únicamente peticiones GET nuevas que necesitan cambiar identidad.
  Future<bool> intercept(
    InAppWebViewController controller,
    NavigationAction action,
  ) async {
    final request = action.request;
    if (!action.isForMainFrame ||
        (request.method ?? 'GET').toUpperCase() != 'GET') {
      return false;
    }
    if (BrowserWebkitBridge.required &&
        (action.navigationType == NavigationType.BACK_FORWARD ||
            action.navigationType == NavigationType.RELOAD)) {
      return false;
    }
    final url = request.url?.toString();
    if (url == null) return false;
    final desktop = usesDesktop(url);
    final aligned = BrowserSiteProfile.alignYouTubeHost(url, desktop: desktop);
    if (desktop == _desktopApplied && aligned == null) return false;
    final target = aligned ?? url;
    final applied = await _apply(controller, url: target, desktop: desktop);
    if (!isAlive()) return true;
    if (!applied) return false;
    await controller.loadUrl(
      urlRequest: aligned != null ? URLRequest(url: WebUri(target)) : request,
    );
    return true;
  }

  /// Aplica un cambio explícito del menú; en YouTube alinea host móvil/escritorio
  /// preservando la posición de reproducción activa para continuidad musical.
  Future<void> applyPreference(
    InAppWebViewController controller,
    String currentUrl,
  ) async {
    final revision = ++_revision;
    final desktop = usesDesktop(currentUrl);
    int? resumeSec;
    if (BrowserSiteProfile.isYouTubeUrl(currentUrl)) {
      try {
        final rawState = await controller.evaluateJavascript(
          source: BrowserScripts.readMediaStateScript,
        );
        if (rawState is String && rawState.isNotEmpty) {
          final decoded = jsonDecode(rawState);
          if (decoded is Map && decoded['currentTime'] is num) {
            resumeSec = (decoded['currentTime'] as num).floor();
          }
        }
      } catch (_) {}
    }
    if (!isAlive() || revision != _revision) return;
    if (!await _apply(controller, url: currentUrl, desktop: desktop)) {
      return;
    }
    if (!isAlive() || revision != _revision) return;
    final liveUrl = (await controller.getUrl())?.toString() ?? currentUrl;
    final aligned = BrowserSiteProfile.alignYouTubeHost(
      liveUrl,
      desktop: desktop,
      resumeSeconds: resumeSec,
    );
    if (aligned != null) {
      await controller.loadUrl(urlRequest: URLRequest(url: WebUri(aligned)));
    } else {
      await controller.reload();
    }
  }

  /// Añade el viewport antes de cargar y actualiza la identidad nativa atómica.
  Future<bool> _apply(
    InAppWebViewController controller, {
    required String url,
    required bool desktop,
  }) async {
    try {
      final nativeReady = await _applyNativeIdentity(
        controller,
        url: url,
        desktop: desktop,
      );
      if (!nativeReady || !isAlive()) return false;
      await controller.removeUserScriptsByGroupName(groupName: _viewportGroup);
      if (!isAlive()) return false;
      final isNativeDesktop =
          Platform.isWindows || Platform.isMacOS || Platform.isLinux;
      if (desktop && !isNativeDesktop) {
        await controller.addUserScript(
          userScript: usesAdaptiveDesktop(url)
              ? adaptiveDesktopViewportScript
              : viewportScript,
        );
      } else if (!desktop && requiresMobile(url)) {
        await controller.addUserScript(userScript: mobileViewportScript);
      }
      _desktopApplied = desktop;
      debugPrint('[NanoBrowser][Identity] host=${Uri.tryParse(url)?.host ?? url} desktop=$desktop deviceWidth=${usesDeviceWidth(url)} adaptive=${usesAdaptiveDesktop(url)} applied=true');
      return true;
    } on PlatformException {
      return false;
    }
  }

  static UserScript get viewportScript =>
      BrowserViewportScripts.buildUserScript(BrowserViewportScripts.desktop);
  static UserScript get mobileViewportScript =>
      BrowserViewportScripts.buildUserScript(
        BrowserWebkitBridge.required
            ? BrowserViewportScripts.mobileIos
            : BrowserViewportScripts.mobile,
      );
  static UserScript get adaptiveDesktopViewportScript =>
      BrowserViewportScripts.buildUserScript(
        BrowserWebkitBridge.required
            ? BrowserViewportScripts.mobileIos
            : BrowserViewportScripts.adaptiveDesktop,
      );
}
