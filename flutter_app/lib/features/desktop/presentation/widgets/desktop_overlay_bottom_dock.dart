import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_stream_chrome.dart';

/// Dock inferior retráctil del escritorio remoto con soporte seguro para
/// muescas/safe areas en vertical y horizontal y respeto a movimiento reducido.
class DesktopOverlayBottomDock extends StatelessWidget {
  final NanoColors colors;
  final bool visible;
  final Duration animDuration;
  final EdgeInsets padding;
  final bool isLandscape;
  final DesktopPointerMode pointerMode;
  final bool keyboardVisible;
  final double zoom;
  final VoidCallback onTouch;
  final VoidCallback? onPan;
  final VoidCallback onTrackpad;
  final VoidCallback onKeyboard;
  final VoidCallback onZoom;
  final VoidCallback? onCommands;
  final VoidCallback onApps;
  final VoidCallback onMore;

  const DesktopOverlayBottomDock({
    super.key,
    required this.colors,
    required this.visible,
    required this.animDuration,
    required this.padding,
    required this.isLandscape,
    required this.pointerMode,
    required this.keyboardVisible,
    required this.zoom,
    required this.onTouch,
    this.onPan,
    required this.onTrackpad,
    required this.onKeyboard,
    required this.onZoom,
    this.onCommands,
    required this.onApps,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedPositioned(
      duration: animDuration,
      curve: Curves.easeOutCubic,
      bottom: visible ? (padding.bottom + 8.0) : -140,
      left: 0,
      right: 0,
      child: Padding(
        padding: EdgeInsets.only(
          left: isLandscape ? math.max(12.0, padding.left + 16.0) : 10.0,
          right: isLandscape ? math.max(12.0, padding.right + 16.0) : 10.0,
        ),
        child: DesktopStreamBottomBar(
          colors: colors,
          pointerMode: pointerMode,
          keyboardVisible: keyboardVisible,
          zoom: zoom,
          compact: isLandscape,
          floating: true,
          onTouch: onTouch,
          onPan: onPan,
          onTrackpad: onTrackpad,
          onKeyboard: onKeyboard,
          onZoom: onZoom,
          onCommands: onCommands,
          onApps: onApps,
          onMore: onMore,
        ),
      ),
    );
  }
}
