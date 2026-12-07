// desktop_overlay_bottom_dock.dart — Posicionador animado del dock inferior VNC.
//
// QUÉ HACE: Anima la entrada y salida vertical de [DesktopStreamBottomBar]
//   respetando los insets reales del sistema (`MediaQuery.paddingOf`).
// CÓMO FUNCIONA: Usa [AnimatedPositioned] dentro del [Stack] del overlay y
//   centra la cápsula con [Center] para que en modo horizontal flote de forma
//   compacta y equilibrada sin estirarse de borde a borde.
// POR QUÉ EXISTE: Separa la geometría de posicionamiento y safe areas del
//   contenido interactivo del dock (SRP - SOLID).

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
    final horizontalLeft = isLandscape ? math.max(12.0, padding.left + 12.0) : 10.0;
    final horizontalRight = isLandscape ? math.max(12.0, padding.right + 12.0) : 10.0;
    final bottomOffset = padding.bottom + (isLandscape ? 6.0 : 8.0);

    return AnimatedPositioned(
      duration: animDuration,
      curve: Curves.easeOutCubic,
      bottom: visible ? bottomOffset : -140,
      left: 0,
      right: 0,
      child: Padding(
        padding: EdgeInsets.only(left: horizontalLeft, right: horizontalRight),
        // Centra la cápsula para que en modo horizontal mantenga un ancho
        // compacto y ergonómico sin invadir las esquinas del escritorio.
        child: Center(
          child: DesktopStreamBottomBar(
            colors: colors,
            pointerMode: pointerMode,
            keyboardVisible: keyboardVisible,
            zoom: zoom,
            compact: isLandscape,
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
      ),
    );
  }
}
