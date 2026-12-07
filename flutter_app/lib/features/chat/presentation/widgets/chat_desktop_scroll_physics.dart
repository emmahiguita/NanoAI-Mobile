import 'package:flutter/widgets.dart';

/// Sigue el final del historial de Windows cuando las burbujas cambian de alto.
class ChatDesktopScrollPhysics extends BouncingScrollPhysics {
  const ChatDesktopScrollPhysics({super.parent});

  /// Conserva el ajuste al combinarlo con las físicas de la plataforma.
  @override
  ChatDesktopScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      ChatDesktopScrollPhysics(parent: buildParent(ancestor));

  /// Ancla el borde inferior durante el layout sólo si el lector seguía al final.
  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) {
    final previousEnd = oldPosition.maxScrollExtent;
    final nextEnd = newPosition.maxScrollExtent;
    if (!isScrolling &&
        nextEnd.isFinite &&
        nextEnd != previousEnd &&
        (newPosition.pixels - previousEnd).abs() <= 0.5) {
      return nextEnd;
    }
    return super.adjustPositionForNewDimensions(
      oldPosition: oldPosition,
      newPosition: newPosition,
      isScrolling: isScrolling,
      velocity: velocity,
    );
  }
}
