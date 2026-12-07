// QUÉ: Instancia nativa única por pestaña y dueña de su estado visual temporal.
// CÓMO: Mantiene la sesión con keepAlive y delega render, overlays y popups en partes modulares.
// POR QUÉ: Permite renderizado fluido sin pérdida de estado y arquitectura SOLID (< 150 líneas).

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/browser_credential_notifier.dart';
import '../../application/browser_fullscreen_coordinator.dart';
import '../../application/browser_privacy_shield_notifier.dart';
import '../../domain/browser_privacy_shield_rules.dart';
import '../../application/browser_tab_notifier.dart';
import '../../application/browser_webview_registry.dart';
import '../../domain/browser_navigation_policy.dart';
import '../../domain/browser_site_profile.dart';
import '../../domain/browser_tab_model.dart';
import '../../infrastructure/browser_brave_bindings.dart';
import '../../infrastructure/browser_navigation_privacy.dart';
import '../../infrastructure/browser_pull_to_refresh.dart';
import '../../infrastructure/browser_renderer_monitor.dart';
import '../../infrastructure/browser_scripts.dart';
import '../../infrastructure/browser_security_firewall.dart';
import '../../infrastructure/browser_system_web_session.dart';
import '../../infrastructure/browser_webkit_bridge.dart';
import '../../infrastructure/google_session_cookie_bridge.dart';
import 'package:nanoai/features/account/presentation/google_account_provider.dart';
import 'browser_dialog_helper.dart';
import 'browser_oauth_popup_layer.dart';
import 'browser_site_theme.dart';
import 'browser_system_session_notice.dart';
import 'browser_web_identity_coordinator.dart';
import 'browser_webview_lifecycle_handler.dart';
import 'browser_webview_overlays.dart';
import 'browser_webview_surface.dart';
import 'browser_window_card_frame.dart';
import 'browser_window_thumbnail_preview.dart';

part 'single_browser_instance_lifecycle.part.dart';
part 'single_browser_instance_nav.part.dart';
part 'single_browser_instance_popups.part.dart';
part 'single_browser_instance_prompts.part.dart';

class SingleBrowserInstanceWidget extends ConsumerStatefulWidget {
  const SingleBrowserInstanceWidget({
    super.key,
    required this.tab,
    required this.onToggleMinimize,
    required this.onToggleMaximize,
    required this.onClose,
    this.isMaximized = false,
    this.isMinimized = false,
    this.isCurrentActive = false,
    this.fillHeight = false,
    this.showCardHeader = true,
    this.currentZoom = 1.0,
    this.isDesktopMode = false,
    this.isDarkModeWeb = false,
    this.onSelectTab,
    this.onNavigate,
    this.onControllerCreated,
    this.onExternalPrompt,
    this.dragIndex,
  });

  final BrowserTabModel tab;
  final bool isMaximized;
  final bool isMinimized;
  final bool isCurrentActive;
  final bool fillHeight;
  final bool showCardHeader;
  final bool isDesktopMode;
  final bool isDarkModeWeb;
  final double currentZoom;
  final VoidCallback onToggleMinimize;
  final VoidCallback onToggleMaximize;
  final VoidCallback onClose;
  final VoidCallback? onSelectTab;
  final ValueChanged<String>? onNavigate;
  final ValueChanged<InAppWebViewController>? onControllerCreated;
  final void Function(String url)? onExternalPrompt;
  final int? dragIndex;

  @override
  ConsumerState<SingleBrowserInstanceWidget> createState() =>
      _SingleBrowserInstanceWidgetState();
}

class _SingleBrowserInstanceWidgetState
    extends ConsumerState<SingleBrowserInstanceWidget>
    with
        AutomaticKeepAliveClientMixin<SingleBrowserInstanceWidget>,
        _BrowserInstancePromptState,
        _BrowserInstanceLifecycle {
  @override
  bool get wantKeepAlive => true;

  _PendingPopup? _pendingPopup;

  @override
  void dispose() {
    _fullscreenNotifier.exit(widget.tab.id);
    _handler.cancelThumbnail();
    _unregisterEviction();
    _pullToRefresh?.dispose();
    _pullToRefresh = null;
    unawaited(BrowserRendererMonitor.instance.detachTab(widget.tab.id));
    super.dispose();
  }

  /// Compone la vista nativa y sus capas. Las pestañas inactivas no visitadas o
  /// expulsadas por LRU no montan un PlatformView muerto hasta que vuelven a foco.
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final registry = ref.read(browserWebViewRegistryProvider);
    final accent = BrowserSiteTheme.getSiteColor(widget.tab.url);
    final mountWebView = _shouldMountWebView;
    final content = Stack(
      fit: StackFit.expand,
      children: [
        if (mountWebView)
          BrowserWebViewSurface(
            tab: widget.tab,
            registry: registry,
            handler: _handler,
            generation: _webViewGeneration,
            isFull: widget.isMaximized || widget.fillHeight,
            shouldPause: _shouldPause,
            identity: _identity,
            pullToRefreshController: _pullToRefresh,
            onProgress: _updateProgress,
            onTitle: _updateTitle,
            onZoomChanged: _triggerZoomBadge,
            onCreateWindow: _handleCreateWindow,
            onCloseWindow: _onPopupClosed,
          )
        else
          const SizedBox.shrink(),
        BrowserWebViewOverlays(
          tab: widget.tab,
          accentColor: accent,
          showProgress: widget.showCardHeader,
          progressListenable: registry.progressListenableFor(widget.tab.id),
          showSaveBanner: _showSaveBanner,
          pendingDomain: _pendingDomain,
          pendingUser: _pendingUser,
          zoomBadge: _zoomBadge,
          onRetry: _retryPage,
          onRestartRenderer: _restartUnresponsiveRenderer,
          onNavigate: widget.onNavigate,
          onSaveCredential: _confirmSave,
          onDismissCredential: _dismissCredential,
        ),
        if (_pendingPopup != null)
          BrowserOAuthPopupLayer(
            windowId: _pendingPopup!.action.windowId,
            initialRequest: _pendingPopup!.action.request,
            onPopupClosed: () => _onPopupClosed(),
            onGoogleSignIn: _offerGoogleSignIn,
            onPopupCompleted: () => _onPopupClosed(completedByPage: true),
          ),
      ],
    );
    if (!widget.showCardHeader) return content;
    return BrowserWindowCardFrame(
      title: widget.tab.title,
      url: widget.tab.url,
      siteColor: accent,
      isMaximized: widget.isMaximized,
      isMinimized: widget.isMinimized,
      isActive: widget.isCurrentActive,
      fillHeight: widget.fillHeight,
      canGoBack: widget.tab.canGoBack,
      canGoForward: widget.tab.canGoForward,
      dragIndex: widget.dragIndex,
      onReload: _reload,
      onBack: _goBack,
      onForward: _goForward,
      onToggleMinimize: widget.onToggleMinimize,
      onToggleMaximize: widget.onToggleMaximize,
      onClose: widget.onClose,
      onNavigate: widget.onNavigate,
      minimizedPreview: widget.isMinimized
          ? ListenableBuilder(
              listenable: registry.thumbnailRevision,
              builder: (context, _) => BrowserWindowThumbnailPreview(
                tab: widget.tab,
                previewImage: registry.screenshotFor(widget.tab.id),
                footerHint: 'Restaurar',
                onTap: widget.onToggleMinimize,
              ),
            )
          : null,
      child: content,
    );
  }
}
