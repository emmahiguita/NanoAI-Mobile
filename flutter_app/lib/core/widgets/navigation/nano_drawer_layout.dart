import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import '../../theme/nano_breakpoint.dart';

/// Comparte las medidas entre la cabecera, el panel lateral (izquierdo o derecho)
/// y el espacio de la página. Garantiza una única superficie de alto completo
/// sin doble sábana ni solapamientos.
class NanoDrawerLayout {
  NanoDrawerLayout({
    required Size viewport,
    required MediaQueryData media,
    this.onRight = false,
  }) : buttonTop = media.padding.top + _headerGap(viewport, media),
       headerHeight = math.min(
         viewport.height,
         media.padding.top + buttonSize + _headerGap(viewport, media) * 2,
       ),
       buttonLeft = media.padding.left + indicatorInset,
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
       pushesPage = viewport.width - media.padding.horizontal < 800,
       _viewportWidth = viewport.width;

  static const double maxPanelWidth = 288;
  static const double indicatorInset = 12;
  static const double rowHeight = 48;
  static const double indicatorRadius = 24;
  static const double iconSize = 22;
  static const double rowInset = 12;
  static const double buttonSize = 48;
  static const double gap = 8;

  final bool onRight;
  final double _viewportWidth;
  final double buttonTop, headerHeight, buttonLeft, buttonRight;
  final double panelWidth, panelHeight;
  final double _availableContentHeight;
  final bool pushesPage;

  /// Compacta el margen, manteniendo el área táctil y la reserva sincronizadas.
  static double _headerGap(Size viewport, MediaQueryData media) =>
      NanoBreakpoints.isShort(viewport.height - media.viewInsets.bottom)
      ? gap / 2
      : gap;

  /// Posición horizontal izquierda del panel según el lado activo.
  double get panelLeft =>
      onRight ? math.max(0.0, _viewportWidth - panelWidth) : 0.0;

  /// El panel y la página comparten exactamente el mismo límite horizontal sin huecos.
  double get pageInset => panelWidth;

  /// Si el teclado ocupa todo el viewport, mantiene la página disponible.
  bool get canShowMenu =>
      panelWidth >= buttonSize * 3 + gap * 3 &&
      _availableContentHeight >= buttonSize * 2 + gap;
}
