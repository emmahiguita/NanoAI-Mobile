// QUÉ: Monta la vista nativa WebView con escudos de privacidad y prevención de cuelgues.
// CÓMO: Configura InAppWebView con ContentBlockers, handlers de diálogo JS, navegación y render.
// POR QUÉ: Renderiza páginas de forma aislada, fluida y resiliente a procesos caídos (< 195 líneas).

import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/browser_privacy_shield_notifier.dart';
import '../../application/browser_webview_registry.dart';
import '../../domain/browser_navigation_policy.dart';
import '../../domain/browser_privacy_shield_rules.dart';
import '../../domain/browser_tab_model.dart';
import '../../infrastructure/browser_scripts.dart';
import '../../infrastructure/browser_security_firewall.dart';
import 'browser_gesture_arena.dart';
import 'browser_keep_alive_wrapper.dart';
import 'browser_web_identity_coordinator.dart';
import 'browser_webview_lifecycle_handler.dart';

class BrowserWebViewSurface extends ConsumerWidget {
  const BrowserWebViewSurface({
    super.key,
    required this.tab,
    required this.registry,
    required this.handler,
    required this.generation,
    required this.isFull,
    required this.shouldPause,
    required this.identity,
    required this.onProgress,
    required this.onTitle,
    required this.onZoomChanged,
    this.onCreateWindow,
    this.onCloseWindow,
  });

  final BrowserTabModel tab;
  final BrowserWebViewRegistry registry;
  final BrowserWebViewLifecycleHandler handler;
  final int generation;
  final bool isFull;
  final bool shouldPause;
  final BrowserWebIdentityCoordinator identity;
  final ValueChanged<int> onProgress;
  final ValueChanged<String?> onTitle;
  final ValueChanged<double> onZoomChanged;

  /// Petición nativa de nueva ventana (`window.open`). El dueño decide si la
  /// maneja (true: renderizará el popup vinculado por windowId) o la niega.
  final Future<bool?> Function(
    InAppWebViewController controller,
    CreateWindowAction action,
  )?
  onCreateWindow;

  /// Notificación de que el popup llamó `window.close()`.
  final VoidCallback? onCloseWindow;

  /// Mantiene la sesión al cambiar de layout y recrea solo tras perder renderer.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shieldState = ref.watch(
      browserPrivacyShieldProvider.select(
        (s) => (
          effective: s.isEffectiveForUrl(tab.url),
          block3pCookies: s.blockThirdPartyCookies,
          antiFp: s.antiFingerprintingEnabled,
          dataSaver: s.dataSaverEnabled,
          blockImages: s.blockImagesOnCellular,
        ),
      ),
    );
    final initialized = registry.isInitialized(tab.id);
    final desktop = identity.usesDesktop(tab.url);
    final forceMobile = identity.requiresMobile(tab.url);
    final adaptiveDesktop = identity.usesAdaptiveDesktop(tab.url);
    final deviceWidth = identity.usesDeviceWidth(tab.url);
    final prepareInitial = identity.mustPrepareInitial(
      tab.url,
      initialized: initialized,
    );
    final host = Uri.tryParse(tab.url)?.host.toLowerCase() ?? '';
    final isFederatedAuthHost =
        BrowserNavigationPolicy.isOAuthProviderHost(host) ||
        host.endsWith('whatsapp.com') ||
        host.endsWith('youtube.com');

    return BrowserKeepAliveWrapper(
      child: InAppWebView(
        key: ValueKey('wv_${tab.id}_$generation'),
        keepAlive: registry.keepAliveFor(tab.id),
        // Una WebView conservada ya posee documento: reenviar la URL recargaría
        // formularios, vídeo y posición al alternar entre pila, foco y carrusel.
        initialUrlRequest: prepareInitial
            ? null
            : URLRequest(url: WebUri(tab.url)),
        initialSettings:
            BrowserSecurityFirewall.createWebViewSettings(
                isDesktopMode: desktop,
                forceMobileLayout: deviceWidth,
                userAgent: desktop ? BrowserScripts.desktopUserAgent : null,
                enableOAuthPopups: onCreateWindow != null,
                enableAdBlock: shieldState.effective,
                allowThirdPartyCookies:
                    isFederatedAuthHost || !shieldState.block3pCookies,
                dataSaver: shieldState.dataSaver,
                blockImages: shieldState.blockImages,
              )
              // Android usa el mismo zoom CSS en el gesto y en el selector.
              ..builtInZoomControls = !BrowserPinchZoomEngine.usesCssPinch,
        initialUserScripts: UnmodifiableListView<UserScript>([
          if (shieldState.effective) ...[
            UserScript(
              groupName: BrowserPrivacyShieldRules.shieldScriptGroup,
              source: BrowserPrivacyShieldRules.buildShieldScript(
                antiFingerprinting: shieldState.antiFp,
                dataSaver: shieldState.dataSaver,
              ),
              injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
            ),
            // Interceptor + skipper se autolimitan a YouTube: van en toda carga para
            // cubrir también la primera página y la navegación entre hosts.
            UserScript(
              groupName: BrowserPrivacyShieldRules.networkInterceptorScriptGroup,
              source: BrowserPrivacyShieldRules.networkInterceptorScript,
              injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
            ),
            UserScript(
              groupName: BrowserPrivacyShieldRules.youtubeSkipperScriptGroup,
              source: BrowserPrivacyShieldRules.buildYouTubeAdSkipperScript(
                dataSaver: shieldState.dataSaver,
              ),
              injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
            ),
          ],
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
        ]),
        gestureRecognizers: BrowserGestureArena.buildGestureRecognizers(
          isMaximized: isFull,
          isInteractive: true,
        ),
        onWebViewCreated: (controller) {
          handler.onWebViewCreated(controller);
          shouldPause ? registry.pauseTab(tab.id) : registry.resumeTab(tab.id);
          if (prepareInitial) {
            unawaited(identity.loadInitial(controller, tab.url));
          } else {
            controller.getUrl().then((u) {
              if (u == null || u.toString().isEmpty || u.toString() == 'about:blank') {
                controller.loadUrl(urlRequest: URLRequest(url: WebUri(tab.url)));
              }
            }).catchError((_) {});
          }
        },
        onZoomScaleChanged: BrowserPinchZoomEngine.usesCssPinch
            ? null
            : (_, _, scale) => onZoomChanged(scale),
        onLoadStart: handler.onLoadStart,
        onLoadStop: handler.onLoadStop,
        onProgressChanged: (_, progress) => onProgress(progress),
        onTitleChanged: (_, title) => onTitle(title),
        shouldOverrideUrlLoading: handler.navigation.shouldOverrideUrlLoading,
        onDownloadStartRequest: handler.navigation.onDownloadStartRequest,
        onReceivedServerTrustAuthRequest: handler.navigation.requestServerTrust,
        onReceivedHttpAuthRequest: handler.navigation.requestHttpAuth,
        onPermissionRequest: handler.navigation.requestPermission,
        onJsAlert: handler.navigation.requestJsAlert,
        onJsConfirm: handler.navigation.requestJsConfirm,
        onJsPrompt: handler.navigation.requestJsPrompt,
        onReceivedError: handler.onReceivedError,
        onReceivedHttpError: handler.onReceivedHttpError,
        onUpdateVisitedHistory: handler.onUpdateVisitedHistory,
        onRenderProcessGone: handler.onRenderProcessGone,
        onCreateWindow: onCreateWindow,
        onCloseWindow: (controller) => onCloseWindow?.call(),
      ),
    );
  }
}
