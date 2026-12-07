import 'dart:math' as math;
import 'package:flutter/widgets.dart';

/// Comparte las medidas del panel lateral y del acceso flotante en ambos bordes.
class NanoDrawerLayout {
  NanoDrawerLayout({
    required Size viewport,
    required EdgeInsets padding,
    required double viewInsetsBottom,
    this.onRight = false,
  }) : buttonLeft = padding.left + indicatorInset,
       buttonRight = padding.right + indicatorInset,
       panelWidth =
           (onRight ? padding.right : padding.left) +
           math.min(
             viewport.width >= desktopPanelBreakpoint
                 ? desktopMaxPanelWidth
                 : maxPanelWidth,
             math.max(0.0, (viewport.width - padding.horizontal) * .68),
           ),
       panelHeight = math.max(0.0, viewport.height),
       _availableContentHeight = math.max(
         0.0,
         viewport.height -
             padding.top -
             math.max(padding.bottom, viewInsetsBottom) -
             gap * 2,
       ),
       _viewportWidth = viewport.width;

  static const double maxPanelWidth = 288;
  static const double desktopMaxPanelWidth = 320;
  static const double desktopPanelBreakpoint = 1080;
  static const double indicatorInset = 12;
  static const double rowHeight = 48;
  static const double indicatorRadius = 24;
  static const double iconSize = 22;
  static const double rowInset = 12;
  static const double buttonSize = 48;
  static const double gap = 8;
  static const double floatingAccessReserve = buttonSize + 2 * gap;

  final bool onRight;
  final double _viewportWidth;
  final double buttonLeft, buttonRight;
  final double panelWidth, panelHeight;
  final double _availableContentHeight;

  /// Ancho real medido por el `LayoutBuilder` contenedor del drawer.
  double get viewportWidth => _viewportWidth;

  /// Posición horizontal izquierda del panel según el lado activo.
  double get panelLeft =>
      onRight ? math.max(0.0, _viewportWidth - panelWidth) : 0.0;

  /// Si el teclado ocupa todo el viewport, mantiene la página disponible.
  bool get canShowMenu =>
      panelWidth >= buttonSize * 3 + gap * 3 &&
      _availableContentHeight >= buttonSize * 2 + gap;
}
