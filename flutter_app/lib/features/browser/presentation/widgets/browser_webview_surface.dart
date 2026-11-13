// QUÉ: Monta la vista nativa WebView con escudos de privacidad y prevención de cuelgues.
// CÓMO: Configura InAppWebView con ContentBlockers, handlers de diálogo JS, navegación y render.
// POR QUÉ: Renderiza páginas de forma aislada, fluida y resiliente a procesos caídos (< 195 líneas).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/browser_adblock_provider.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../application/browser_webview_registry.dart';
import '../../domain/browser_navigation_policy.dart';
import '../../domain/browser_tab_model.dart';
import '../../infrastructure/browser_scripts.dart';
import '../../infrastructure/browser_security_firewall.dart';
import '../../infrastructure/browser_webkit_bridge.dart';
import 'browser_gesture_arena.dart';
import 'browser_adblock_status_view.dart';
import 'browser_keep_alive_wrapper.dart';
import 'browser_web_identity_coordinator.dart';
import 'browser_webkit_response_policy.dart';
import 'browser_webview_lifecycle_handler.dart';
import 'browser_webview_request_handler.dart';
import 'browser_webview_initial_scripts.dart';
import 'browser_webview_creation_handler.dart';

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
    final filters = ref.watch(browserAdblockProvider);
    if (!filters.ready) {
      return BrowserAdblockStatusView(
        error: filters.initializationError,
        onRetry: () => unawaited(filters.initialize()),
      );
    }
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
        initialUrlRequest:
            prepareInitial || initialized || BrowserWebkitBridge.required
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
              ..builtInZoomControls = !BrowserPinchZoomEngine.usesCssPinch
              ..useShouldInterceptRequest = true
              ..contentBlockers = BrowserWebkitBridge.required
                  ? []
                  : BrowserSecurityFirewall
                        .defaultWebViewSettings
                        .contentBlockers,
        initialUserScripts: BrowserWebViewInitialScripts.build(
          shield: shieldState.effective,
          fingerprint: shieldState.antiFp,
          dataSaver: shieldState.dataSaver,
          desktop: desktop,
          adaptiveDesktop: adaptiveDesktop,
          forceMobile: forceMobile,
        ),
        gestureRecognizers: BrowserGestureArena.buildGestureRecognizers(
          isMaximized: isFull,
          isInteractive: true,
        ),
        onWebViewCreated: (controller) => BrowserWebViewCreationHandler.attach(
          controller,
          handler: handler,
          registry: registry,
          initialized: initialized,
          prepareInitial: prepareInitial,
          pause: shouldPause,
        ),
        onZoomScaleChanged: BrowserPinchZoomEngine.usesCssPinch
            ? null
            : (controller, _, scale) {
                if (handler.owns(controller)) onZoomChanged(scale);
              },
        onLoadStart: (controller, url) {
          unawaited(filters.refresh());
          handler.onLoadStart(controller, url);
        },
        onLoadStop: handler.onLoadStop,
        onProgressChanged: (controller, progress) {
          if (handler.owns(controller)) onProgress(progress);
        },
        onTitleChanged: (controller, title) {
          if (handler.owns(controller)) onTitle(title);
        },
        shouldOverrideUrlLoading: handler.navigation.shouldOverrideUrlLoading,
        shouldInterceptRequest: (_, request) =>
            BrowserWebViewRequestHandler.intercept(handler, request),
        onDownloadStartRequest: handler.navigation.onDownloadStartRequest,
        onNavigationResponse: BrowserWebkitBridge.required
            ? BrowserWebkitResponsePolicy.decide
            : null,
        // WebKit valida la cadena con el almacén de confianza del sistema.
        onReceivedServerTrustAuthRequest: BrowserWebkitBridge.required
            ? null
            : handler.navigation.requestServerTrust,
        onReceivedHttpAuthRequest: handler.navigation.requestHttpAuth,
        onPermissionRequest: handler.navigation.requestPermission,
        onJsAlert: handler.navigation.requestJsAlert,
        onJsConfirm: handler.navigation.requestJsConfirm,
        onJsPrompt: handler.navigation.requestJsPrompt,
        onReceivedError: handler.onReceivedError,
        onReceivedHttpError: handler.onReceivedHttpError,
        onUpdateVisitedHistory: handler.onUpdateVisitedHistory,
        onRenderProcessGone: handler.onRenderProcessGone,
        onWebContentProcessDidTerminate: handler.onWebContentProcessDidTerminate,
        onCreateWindow: onCreateWindow,
        onCloseWindow: (controller) => onCloseWindow?.call(),
      ),
    );
  }
}
