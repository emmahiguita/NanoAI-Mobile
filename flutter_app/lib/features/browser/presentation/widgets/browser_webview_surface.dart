// QUÉ: Monta la vista nativa WebView con escudos de privacidad y prevención de cuelgues.
// CÓMO: Configura InAppWebView con ContentBlockers, handlers de diálogo JS, navegación y render.
// POR QUÉ: Renderiza páginas de forma aislada, fluida y resiliente a procesos caídos (< 195 líneas).

import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../browser_ai/application/browser_oauth_helper.dart';
import '../../application/browser_adblock_provider.dart';
import '../../application/browser_fullscreen_coordinator.dart';
import '../../application/browser_network_policy_guard.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../application/browser_thermal_guard.dart';
import '../../application/browser_webview_registry.dart';
import '../../domain/browser_scheme_origin_trust.dart';
import '../../domain/browser_tab_model.dart';
import '../../infrastructure/browser_navigation_privacy.dart';
import '../../infrastructure/browser_pull_to_refresh.dart';
import '../../infrastructure/browser_shield_controller_sync.dart';
import '../../infrastructure/browser_scripts.dart';
import '../../infrastructure/browser_security_firewall.dart';
import '../../infrastructure/browser_webkit_bridge.dart';
import 'browser_context_menu_sheet.dart';
import 'browser_gesture_arena.dart';
import 'browser_adblock_status_view.dart';
import 'browser_keep_alive_wrapper.dart';
import 'browser_web_identity_coordinator.dart';
import 'browser_webkit_response_policy.dart';
import 'browser_webview_lifecycle_handler.dart';
import 'browser_webview_request_handler.dart';
import 'browser_webview_initial_scripts.dart';
import 'browser_webview_creation_handler.dart';

part 'browser_webview_surface_config.part.dart';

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
    this.pullToRefreshController,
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
  final PullToRefreshController? pullToRefreshController;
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
    if (ref.watch(browserPrivacyShieldReadyProvider).isLoading) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }
    final initialized = registry.isInitialized(tab.id);
    final prepareInitial =
        identity.mustPrepareInitial(tab.url, initialized: initialized);
    final cfg = _buildSurfaceConfig(
      ref: ref,
      tab: tab,
      identity: identity,
      initialized: initialized,
      prepareInitial: prepareInitial,
      hasCreateWindow: onCreateWindow != null,
    );

    return BrowserKeepAliveWrapper(
      child: InAppWebView(
        key: ValueKey('wv_${tab.id}_$generation'),
        keepAlive: registry.keepAliveFor(tab.id),
        initialUrlRequest: cfg.initialRequest,
        initialSettings: cfg.initialSettings,
        initialUserScripts: cfg.initialScripts,
        pullToRefreshController: pullToRefreshController,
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
        // En iOS scrollView.zoomScale es independiente de pageZoom; realimentarlo causaría doble zoom.
        onZoomScaleChanged: (BrowserPinchZoomEngine.usesCssPinch || BrowserWebkitBridge.required)
            ? null
            : (c, _, scale) { if (handler.owns(c)) onZoomChanged(scale); },
        onLoadStart: (controller, url) {
          unawaited(filters.refresh());
          BrowserPullToRefresh.syncForUrl(pullToRefreshController, url?.toString() ?? tab.url);
          handler.onLoadStart(controller, url);
        },
        onLoadStop: (controller, url) {
          BrowserPullToRefresh.endRefreshing(pullToRefreshController);
          unawaited(handler.onLoadStop(controller, url));
        },
        onProgressChanged: (controller, progress) { if (handler.owns(controller)) onProgress(progress); },
        onTitleChanged: (controller, title) { if (handler.owns(controller)) onTitle(title); },
        onLongPressHitTestResult: (controller, hitTest) {
          if (!handler.owns(controller)) return;
          unawaited(BrowserContextMenuSheet.handleHitTest(
            context: handler.getContext(), ref: ref, tab: tab,
            controller: controller, hitTest: hitTest, isAlive: handler.isAlive,
          ));
        },
        onEnterFullscreen: (controller) {
          if (handler.owns(controller)) {
            ref.read(browserFullscreenVideoTabProvider.notifier).enter(tab.id);
          }
        },
        onExitFullscreen: (controller) {
          if (handler.owns(controller)) {
            ref.read(browserFullscreenVideoTabProvider.notifier).exit(tab.id);
          }
        },
        shouldOverrideUrlLoading: handler.navigation.shouldOverrideUrlLoading,
        shouldInterceptRequest: (controller, request) =>
            BrowserWebViewRequestHandler.intercept(handler, controller, request),
        onDownloadStartRequest: (controller, request) async {
          if (!handler.owns(controller)) return;
          await handler.navigation.onDownloadStartRequest(controller, request);
        },
        onNavigationResponse: BrowserWebkitBridge.required
            ? BrowserWebkitResponsePolicy.decide
            : null,
        onReceivedServerTrustAuthRequest: BrowserWebkitBridge.required
            ? null
            : handler.navigation.requestServerTrust,
        onReceivedHttpAuthRequest: handler.navigation.requestHttpAuth,
        onPermissionRequest: handler.navigation.requestPermission,
        onGeolocationPermissionsShowPrompt: handler.navigation.requestGeolocationPermission,
        onJsAlert: handler.navigation.requestJsAlert,
        onJsConfirm: handler.navigation.requestJsConfirm,
        onJsPrompt: handler.navigation.requestJsPrompt,
        onReceivedError: (controller, req, err) {
          BrowserPullToRefresh.endRefreshing(pullToRefreshController);
          handler.onReceivedError(controller, req, err);
        },
        onReceivedHttpError: handler.onReceivedHttpError,
        onConsoleMessage: handler.onConsoleMessage,
        onUpdateVisitedHistory: (controller, url, isReload) {
          if (handler.owns(controller)) {
            BrowserPullToRefresh.syncForUrl(pullToRefreshController, url?.toString() ?? tab.url);
          }
          unawaited(handler.onUpdateVisitedHistory(controller, url, isReload));
        },
        onRenderProcessGone: handler.onRenderProcessGone,
        onWebContentProcessDidTerminate: handler.onWebContentProcessDidTerminate,
        onCreateWindow: onCreateWindow,
        onCloseWindow: (controller) => onCloseWindow?.call(),
      ),
    );
  }
}
