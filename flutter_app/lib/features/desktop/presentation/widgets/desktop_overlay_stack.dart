import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_controls_overlay.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_overlay_auto_hide.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_overlay_bottom_dock.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_overlay_chrome_trigger.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_overlay_top_bar.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_stream_chrome.dart';

/// Árbol visual del overlay del escritorio remoto, separado de la máquina de
/// estados de auto-ocultamiento para mantener ambos archivos cortos y claros.
class DesktopOverlayStack extends StatelessWidget {
  final DesktopControlsOverlay overlay;
  final DesktopOverlayAutoHideController autoHide;
  final VoidCallback onScheduleHide;

  const DesktopOverlayStack({
    super.key,
    required this.overlay,
    required this.autoHide,
    required this.onScheduleHide,
  });

  VoidCallback? _withTimerReset(VoidCallback? action) => action == null
      ? null
      : () {
          onScheduleHide();
          action();
        };

  @override
  Widget build(BuildContext context) {
    final accent = overlay.colors.chromeActive;
    final padding = MediaQuery.paddingOf(context);
    final animDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 240);
    final isLandscape = overlay.isLandscape;
    final isExpanded = overlay.windowMode == DesktopWindowMode.expanded;
    final topInset =
        isLandscape ? (padding.top > 0 ? padding.top : 8.0) : (padding.top + 8);
    final leftInset = math.max(14.0, padding.left + 8.0);
    final rightInset = math.max(14.0, padding.right + 8.0);

    return ListenableBuilder(
      listenable: autoHide,
      builder: (context, _) => Stack(
        fit: StackFit.loose,
        clipBehavior: Clip.none,
        children: [
          DesktopOverlayTopBar(
            colors: overlay.colors,
            hidden: autoHide.chromeHidden,
            animDuration: animDuration,
            topInset: topInset,
            horizontalLeft: isLandscape ? leftInset : 8.0,
            horizontalRight: isLandscape ? rightInset : 8.0,
            isExpanded: isExpanded,
            isLandscape: isLandscape,
            fitMode: overlay.fitMode,
            dockOpen: autoHide.bottomDockVisible,
            onMore: overlay.onMore,
            onToolsToggle: () => autoHide.toggleBottomDock(
              connected: overlay.connected,
              isExpanded: isExpanded,
              keyboardVisible: overlay.keyboardVisible,
            ),
            onMinimize: overlay.onMinimize,
            onFullscreen: overlay.onFullscreen,
            onBack: overlay.onBack,
            onRotate: overlay.onRotate ?? overlay.onWindowModeToggle,
            onAspectModeToggle: overlay.onAspectModeToggle,
            onZoomIn: overlay.onZoomIn ?? overlay.onZoom,
          ),
          DesktopOverlayBottomDock(
            colors: overlay.colors,
            visible: autoHide.bottomDockVisible &&
                !autoHide.chromeHidden &&
                !overlay.keyboardVisible,
            animDuration: animDuration,
            padding: padding,
            isLandscape: isLandscape,
            pointerMode: overlay.pointerMode,
            keyboardVisible: overlay.keyboardVisible,
            zoom: overlay.zoom,
            onTouch: _withTimerReset(overlay.onTouch)!,
            onPan: _withTimerReset(overlay.onPan),
            onTrackpad: _withTimerReset(overlay.onTrackpad)!,
            onKeyboard: _withTimerReset(overlay.onKeyboard)!,
            onZoom: _withTimerReset(overlay.onZoom)!,
            onCommands: _withTimerReset(overlay.onCommands),
            onApps: _withTimerReset(overlay.onApps)!,
            onMore: _withTimerReset(overlay.onMore)!,
          ),
          if (autoHide.chromeHidden && overlay.connected)
            Positioned(
              top: topInset,
              left: 0,
              right: 0,
              child: DesktopOverlayChromeTrigger(
                accent: accent,
                isLandscape: isLandscape,
                onTap: () {
                  HapticFeedback.lightImpact();
                  autoHide.showChrome(
                    connected: overlay.connected,
                    isExpanded: isExpanded,
                    keyboardVisible: overlay.keyboardVisible,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
