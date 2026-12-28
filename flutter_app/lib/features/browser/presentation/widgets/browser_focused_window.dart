// browser_focused_window.dart — Ventana enfocada del navegador con DevTools acoplable.
// QUÉ HACE: Presenta la pestaña activa, el carrusel 3D o la vista dividida web + DevTools
//   preservando la sesión nativa con `InAppWebViewKeepAlive`.
// CÓMO FUNCIONA: Conecta `BrowserWindowTopBar`, `BrowserWindowTabsStrip` y `_buildInteractiveBody`
//   adaptándose automáticamente a orientación vertical y horizontal sin desmontar el WebView.
// POR QUÉ EXISTE: Coordina navegación y herramientas en tiempo real en < 199 líneas (SRP).

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/platform/nano_desktop_interaction_layer.dart';
import 'package:nanoai/core/widgets/nano_viewport_column.dart';
import '../../../../core/widgets/navigation/nano_drawer_header.dart';
import '../../application/browser_devtools_telemetry.dart';
import '../../application/browser_fullscreen_coordinator.dart';
import '../../application/browser_tab_notifier.dart';
import '../../application/browser_webview_registry.dart';
import '../../domain/browser_service_inspector_script.dart';
import '../../domain/browser_tab_model.dart';
import '../../infrastructure/browser_system_web_session.dart';
import 'browser_3d_carousel_view.dart';
import 'browser_dialog_helper.dart';
import 'browser_display_mode.dart';
import 'browser_find_in_page_widget.dart';
import 'browser_media_mini_player.dart';
import 'browser_resizable_split.dart';
import 'browser_service_inspector_sheet.dart';
import 'browser_window_tabs_strip.dart';
import 'browser_window_top_bar.dart';
import 'single_browser_instance_widget.dart';

part 'browser_focused_window_actions.part.dart';
part 'browser_focused_window_header.part.dart';

class BrowserFocusedWindow extends ConsumerWidget {
  final BrowserTabState tabState;
  final BrowserDisplayMode displayMode;
  final bool isEmbedded, isDesktopMode, isDarkModeWeb, showFindInPage;
  final Set<String> minimizedWindowIds;
  final String? maximizedWindowId;
  final Key Function(String) instanceKeyForTab;
  final VoidCallback? onExit, onToggleDesktopMode;
  final VoidCallback onAddTab, onCloseFindInPage;
  final ValueChanged<BuildContext> onOpenOptions;
  final ValueChanged<BrowserDisplayMode> onDisplayMode;
  final ValueChanged<String> onCloseTab, onSelectTab, onSelectFocusedTab;
  final void Function(int oldIndex, int newIndex) onReorderTabs;
  final ValueChanged<String> onToggleMinimize, onToggleMaximize;
  final void Function(String tabId, String url) onNavigate;

  const BrowserFocusedWindow({
    super.key,
    required this.tabState,
    required this.displayMode,
    required this.isEmbedded,
    required this.isDesktopMode,
    required this.isDarkModeWeb,
    required this.showFindInPage,
    required this.minimizedWindowIds,
    required this.maximizedWindowId,
    required this.instanceKeyForTab,
    required this.onAddTab,
    required this.onCloseFindInPage,
    required this.onOpenOptions,
    required this.onDisplayMode,
    required this.onCloseTab,
    required this.onSelectTab,
    required this.onSelectFocusedTab,
    required this.onReorderTabs,
    required this.onToggleMinimize,
    required this.onToggleMaximize,
    required this.onNavigate,
    this.onExit,
    this.onToggleDesktopMode,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final registry = ref.read(browserWebViewRegistryProvider);
    final isDevToolsDocked = ref.watch(
      browserDevToolsTelemetryProvider.select((s) => s.isDockedOpen),
    );
    final active = tabState.activeTab;
    final inVideoFullscreen =
        ref.watch(browserFullscreenVideoTabProvider) == active.id;
    final carousel =
        !inVideoFullscreen && displayMode == BrowserDisplayMode.carousel3D;
    final radius = (isEmbedded && !inVideoFullscreen) ? 16.0 : 0.0;
    final activeUri = Uri.tryParse(active.url);
    final isYouTube =
        activeUri != null && BrowserSystemWebSession.isYouTube(activeUri);
    final topBar = BrowserWindowTopBar(
      activeTab: active,
      progressListenable: registry.progressListenableFor(active.id),
      tabCount: tabState.tabs.length,
      displayMode: displayMode,
      controller: registry.controllerFor(active.id),
      isDevToolsOpen: isDevToolsDocked,
      isDesktopMode: isDesktopMode,
      onToggleDesktopMode: onToggleDesktopMode,
      showMinimizePlayer:
          isYouTube || (registry.isTabMediaActive?.call(active.id) ?? false),
      onMinimizePlayer: () => _minimizeMediaTab(ref, active),
      onToggleDevTools: () {
        registry.controllerFor(active.id)?.evaluateJavascript(
          source: 'window.__nanoMediaBridge?.markBackground?.(3500);',
        );
        ref.read(browserDevToolsTelemetryProvider).toggleDocked();
      },
      onExit: onExit,
      onBack: () => _nav(ref, registry, active, false),
      onForward: () => _nav(ref, registry, active, true),
      onReload: () => registry.controllerFor(active.id)?.reload(),
      onStop: () => _stop(ref, registry, active.id),
      onMinimize: () => onToggleMinimize(active.id),
      onMaximize: () => onToggleMaximize(active.id),
      onClose: () => onCloseTab(active.id),
      onOpenOptionsMenu: onOpenOptions,
      onNavigate: (url) => onNavigate(active.id, url),
      onDisplayMode: onDisplayMode,
    );

    final viewport = NanoViewportColumn(
      header: inVideoFullscreen
          ? const SizedBox.shrink()
          : _buildBrowserWindowHeader(
              context: context,
              topBar: topBar,
              registry: registry,
              active: active,
              carousel: carousel,
            ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          _buildInteractiveBody(
            context: context,
            ref: ref,
            registry: registry,
            active: active,
            carousel: carousel,
            isDevToolsDocked: isDevToolsDocked && !inVideoFullscreen,
          ),
          if (!carousel && !inVideoFullscreen)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: BrowserMediaMiniPlayer(
                activeTabId: active.id,
                onFocusTab: onSelectFocusedTab,
              ),
            ),
        ],
      ),
    );

    final wrappedViewport = _wrapDesktopInspectorShortcuts(
      context: context,
      ref: ref,
      registry: registry,
      active: active,
      child: viewport,
    );
    return _frameViewport(context, radius, wrappedViewport);
  }

  Widget _page(
    BuildContext context,
    WidgetRef ref,
    BrowserTabModel tab, {
    bool isActive = true,
  }) => SingleBrowserInstanceWidget(
    key: instanceKeyForTab(tab.id),
    tab: tab,
    fillHeight: true,
    showCardHeader: false,
    isMinimized: false,
    isMaximized: true,
    isCurrentActive: isActive,
    currentZoom: (Platform.isWindows || Platform.isMacOS || Platform.isLinux)
        ? (tab.zoomLevel * (ref.watch(nanoDesktopZoomProvider) / 0.90))
            .clamp(0.50, 2.50)
        : tab.zoomLevel,
    isDesktopMode: isDesktopMode,
    isDarkModeWeb: isDarkModeWeb,
    onToggleMinimize: () => onToggleMinimize(tab.id),
    onToggleMaximize: () => onToggleMaximize(tab.id),
    onClose: () => onCloseTab(tab.id),
    onControllerCreated: (c) =>
        ref.read(browserWebViewRegistryProvider).attachController(tab.id, c),
    onNavigate: (url) => onNavigate(tab.id, url),
    onExternalPrompt: (url) =>
        BrowserDialogHelper.promptExternalApp(context, url),
  );
}
