import 'dart:math' as math;
import 'package:flutter/widgets.dart';

/// Comparte las medidas del panel lateral y del acceso flotante en ambos bordes.
class NanoDrawerLayout {
  NanoDrawerLayout({
    required Size viewport,
    required MediaQueryData media,
    this.onRight = false,
  }) : buttonLeft = media.padding.left + indicatorInset,
       buttonRight = media.padding.right + indicatorInset,
       panelWidth =
           (onRight ? media.padding.right : media.padding.left) +
           math.min(
             maxPanelWidth,
             math.max(0.0, (viewport.width - media.padding.horizontal) * .68),
           ),
       panelHeight = math.max(0.0, viewport.height),
       _availableContentHeight = math.max(
         0.0,
         viewport.height -
             media.padding.top -
             math.max(media.padding.bottom, media.viewInsets.bottom) -
             gap * 2,
       ),
       _viewportWidth = viewport.width;

  static const double maxPanelWidth = 288;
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

  /// Posición horizontal izquierda del panel según el lado activo.
  double get panelLeft =>
      onRight ? math.max(0.0, _viewportWidth - panelWidth) : 0.0;

  /// Si el teclado ocupa todo el viewport, mantiene la página disponible.
  bool get canShowMenu =>
      panelWidth >= buttonSize * 3 + gap * 3 &&
      _availableContentHeight >= buttonSize * 2 + gap;
}
