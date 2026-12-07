import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/browser_devtools_telemetry.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../application/browser_tab_notifier.dart';
import '../../application/browser_webview_registry.dart';
import '../../domain/browser_navigation_policy.dart';
import '../../domain/browser_privacy_shield_rules.dart';
import '../../domain/tiktok_web_policy.dart';
import '../../infrastructure/browser_https_first_guard.dart';
import '../../infrastructure/browser_navigation_privacy.dart';
import '../../infrastructure/browser_security_firewall.dart';
import '../../infrastructure/browser_system_web_session.dart';
import '../../infrastructure/browser_webkit_bridge.dart';
import 'browser_external_app_dispatcher.dart';
import 'browser_download_prompt.dart';
import 'browser_https_interstitial_dialog.dart';
import 'browser_security_dialogs.dart';
import 'browser_web_identity_coordinator.dart';
import 'browser_webview_dialog_guard.dart';

part 'browser_navigation_guard_handlers.part.dart';
part 'browser_navigation_guard_shield.part.dart';

class BrowserWebViewNavigationGuard {
  BrowserWebViewNavigationGuard({
    required BuildContext Function() context,
    required WidgetRef ref,
    required this.isAlive,
    required this.identity,
    this.tabId = 'default',
    this.onExternalPrompt,
    this.externalAppLauncher,
    this.externalAppBehavior,
  }) : _ref = ref,
       _dialogs = BrowserWebViewDialogGuard(
         context: context,
         ref: ref,
         isAlive: isAlive,
       ),
       _dispatcher = BrowserExternalAppDispatcher(
         externalAppLauncher: externalAppLauncher,
         externalAppBehavior: externalAppBehavior,
         onExternalPrompt: onExternalPrompt,
       );

  final WidgetRef _ref;
  final String tabId;
  final bool Function() isAlive;
  final BrowserWebIdentityCoordinator identity;
  final void Function(String url)? onExternalPrompt;
  final Future<bool> Function(Uri uri)? externalAppLauncher;
  final ExternalAppBehavior Function()? externalAppBehavior;
  final BrowserWebViewDialogGuard _dialogs;
  final BrowserExternalAppDispatcher _dispatcher;
  bool _downloadInProgress = false;

  bool allowsLoad(InAppWebViewController controller, String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) {
      controller.stopLoading();
      return false;
    }
    final targetType = BrowserNavigationPolicy.classifyUri(uri);
    if (targetType == NavigationTargetType.web) {
      final evaluation = BrowserSecurityFirewall.evaluateUri(uri);
      if (evaluation.isAllowed) return true;
      controller.stopLoading();
      BrowserSecurityDialogs.showWebTargetBlocked(dialogs: _dialogs, controller: controller, uri: uri, evaluation: evaluation, allowLocalPrompt: true, isAlive: isAlive);
      return false;
    }
    if (targetType == NavigationTargetType.internalWeb) {
      if (uri.scheme.toLowerCase() == 'about' &&
          uri.path != 'blank' &&
          uri.toString() != 'about:blank') {
        controller.stopLoading();
        _dialogs.showBlocked(
          url: url,
          reason: 'Recurso about interno no permitido.',
        );
        return false;
      }
      return true;
    }
    controller.stopLoading();
    return false;
  }

  /// Aplica el firewall, el escudo antirrastreo/anuncios y las reglas de navegación.
  Future<NavigationActionPolicy> shouldOverrideUrlLoading(
    InAppWebViewController controller,
    NavigationAction action,
  ) async {
    if (!isAlive()) return NavigationActionPolicy.CANCEL;
    final uri = action.request.url?.uriValue;
    if (uri == null) return NavigationActionPolicy.CANCEL;

    final scheme = uri.scheme.toLowerCase();
    final targetType = BrowserNavigationPolicy.classifyUri(uri);
    if (targetType == NavigationTargetType.web) {
      final evaluation = BrowserSecurityFirewall.evaluateUri(uri);
      if (!evaluation.isAllowed) {
        _reportBlockedToDevTools(uri, action.request.method ?? 'GET', 'Firewall Nano');
        BrowserSecurityDialogs.showWebTargetBlocked(dialogs: _dialogs, controller: controller, uri: uri, evaluation: evaluation, allowLocalPrompt: action.isForMainFrame && (action.hasGesture ?? false), isAlive: isAlive);
        return NavigationActionPolicy.CANCEL;
      }
    }
    final userGesture = action.hasGesture ??
        (BrowserWebkitBridge.required && action.isForMainFrame &&
            action.navigationType == NavigationType.LINK_ACTIVATED);
    final currentWebUri = await controller.getUrl();
    if (!isAlive()) return NavigationActionPolicy.CANCEL;
    final origin = BrowserNavigationPolicy.extractOrigin(
      currentWebUri?.uriValue,
      headers: action.request.headers,
    );

    switch (targetType) {
      case NavigationTargetType.web:
        // Google bloquea `accounts.google.com` en WebView embebido (rrk=46): deriva a Custom Tabs.
        if (action.isForMainFrame &&
            (BrowserSystemWebSession.isGoogleAccountService(uri) ||
                BrowserSystemWebSession.isYouTubeSignIn(uri, source: currentWebUri?.uriValue))) {
          unawaited(BrowserSystemWebSession.open(uri));
          return NavigationActionPolicy.CANCEL;
        }
        final shield = await _applyPrivacyShield(
          controller,
          uri,
          currentWebUri?.uriValue,
          action,
        );
        if (shield != null) return shield;
        if (!isAlive()) return NavigationActionPolicy.CANCEL;
        if (BrowserWebkitBridge.required && action.isForMainFrame) {
          await _ref.read(browserPrivacyShieldProvider.notifier)
              .syncController(controller, uri.toString());
          if (!isAlive()) return NavigationActionPolicy.CANCEL;
        }
        if (await identity.intercept(controller, action)) {
          return NavigationActionPolicy.CANCEL;
        }
        return NavigationActionPolicy.ALLOW;

      case NavigationTargetType.internalWeb:
        return _handleInternalWeb(uri, scheme, origin, targetType, userGesture);
      case NavigationTargetType.phone:
      case NavigationTargetType.email:
      case NavigationTargetType.store:
        return _handleIntentScheme(uri, scheme, origin, targetType, userGesture);
      case NavigationTargetType.externalApp:
        return _handleExternalApp(
          controller,
          uri,
          scheme,
          origin,
          targetType,
          userGesture,
          isMainFrame: action.isForMainFrame,
        );
      case NavigationTargetType.unsupported:
        return _handleUnsupported(uri, scheme, origin, targetType, userGesture);
    }
  }

  /// Reporta bloqueos del firewall/escudo a DevTools en vivo sin sobrecarga cuando está cerrado.
  void _reportBlockedToDevTools(Uri uri, String method, String reason) {
    final telemetry = _ref.read(browserDevToolsTelemetryProvider);
    if (!telemetry.isCaptureActive) return;
    telemetry.onNativeRequestIntercepted(
      tabId: tabId,
      url: uri.toString(),
      method: method,
      initiator: 'document',
      blockedReason: reason,
    );
  }

  Future<void> onDownloadStartRequest(InAppWebViewController controller, DownloadStartRequest request) =>
      _handleDownloadStart(controller, request);
  Future<ServerTrustAuthResponse?> requestServerTrust(InAppWebViewController controller, URLAuthenticationChallenge challenge) =>
      _dialogs.requestServerTrust(challenge);
  Future<HttpAuthResponse?> requestHttpAuth(InAppWebViewController controller, URLAuthenticationChallenge challenge) =>
      _dialogs.requestHttpAuth(challenge);
  Future<PermissionResponse> requestPermission(InAppWebViewController controller, PermissionRequest request) =>
      _dialogs.requestPermission(request);
  Future<GeolocationPermissionShowPromptResponse?> requestGeolocationPermission(InAppWebViewController controller, String origin) =>
      _dialogs.requestGeolocationPermission(origin);
  Future<JsAlertResponse?> requestJsAlert(InAppWebViewController controller, JsAlertRequest request) =>
      _dialogs.requestJsAlert(request);
  Future<JsConfirmResponse?> requestJsConfirm(InAppWebViewController controller, JsConfirmRequest request) =>
      _dialogs.requestJsConfirm(request);
  Future<JsPromptResponse?> requestJsPrompt(InAppWebViewController controller, JsPromptRequest request) =>
      _dialogs.requestJsPrompt(request);
}
