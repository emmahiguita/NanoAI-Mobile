/// Calculador adaptativo de trayectorias gestuales — Nano Mobile Engine
///
/// QUÉ HACE: Calcula coordenadas seguras `(startX, startY) -> (endX, endY)` para
///   hacer scroll vertical u horizontal eligiendo el contenedor desplazable real.
/// CÓMO FUNCIONA: Filtra nodos `scrollable` según orientación (evitando agarrar
///   carruseles horizontales de filtros cuando se pide scroll vertical) y aplica
///   márgenes de seguridad anti-gestos del sistema (status bar, back lateral, home).
/// POR QUÉ EXISTE: Corrige el fallo de elegir `scrollables.first` a ciegas, que
///   hacía fallar el scroll en WhatsApp, YouTube, Instagram y Telegram.
library;

import 'dart:math' as math;

import '../perception/nano_snapshot.dart';

final class SwipeCoordinates {
  const SwipeCoordinates({
    required this.startX,
    required this.startY,
    required this.endX,
    required this.endY,
  });

  final int startX;
  final int startY;
  final int endX;
  final int endY;
}

abstract final class AdaptiveSwipeCalculator {
  /// Calcula la trayectoria gestual adaptada al mejor contenedor y bordes seguros.
  static SwipeCoordinates calculate({
    required String direction,
    required NanoSnapshot snapshot,
  }) {
    final dir = direction.toLowerCase().trim();
    final isHorizontal = dir == 'left' || dir == 'right';
    final viewport = _estimateViewport(snapshot);
    final targetArea = _pickScrollArea(
      snapshot: snapshot,
      viewport: viewport,
      isHorizontal: isHorizontal,
    );

    // Márgenes anti-gesto Android (evita bajar notificaciones, gesto atrás o Home).
    final safeLeft = (viewport.left + viewport.width * 0.10).round();
    final safeRight = (viewport.left + viewport.width * 0.90).round();
    final safeTop = (viewport.top + viewport.height * 0.14).round();
    final safeBottom = (viewport.top + viewport.height * 0.85).round();

    final l = math.max(targetArea.left, safeLeft);
    final t = math.max(targetArea.top, safeTop);
    final r = math.min(targetArea.right, safeRight);
    final b = math.min(targetArea.bottom, safeBottom);

    final effL = r > l + 24 ? l : safeLeft;
    final effR = r > l + 24 ? r : safeRight;
    final effT = b > t + 48 ? t : safeTop;
    final effB = b > t + 48 ? b : safeBottom;

    final cx = ((effL + effR) / 2).round();
    final cy = ((effT + effB) / 2).round();
    final w = effR - effL;
    final h = effB - effT;

    switch (dir) {
      case 'down':
        return SwipeCoordinates(
          startX: cx,
          startY: (effT + (h * 0.24)).round(),
          endX: cx,
          endY: (effT + (h * 0.76)).round(),
        );
      case 'left':
        return SwipeCoordinates(
          startX: (effL + (w * 0.82)).round(),
          startY: cy,
          endX: (effL + (w * 0.18)).round(),
          endY: cy,
        );
      case 'right':
        return SwipeCoordinates(
          startX: (effL + (w * 0.18)).round(),
          startY: cy,
          endX: (effL + (w * 0.82)).round(),
          endY: cy,
        );
      case 'up':
      default:
        return SwipeCoordinates(
          startX: cx,
          startY: (effT + (h * 0.76)).round(),
          endX: cx,
          endY: (effT + (h * 0.24)).round(),
        );
    }
  }

  /// Selecciona el contenedor scrollable más apto según si el gesto es vertical u horizontal.
  static NanoBounds _pickScrollArea({
    required NanoSnapshot snapshot,
    required NanoBounds viewport,
    required bool isHorizontal,
  }) {
    final scrollables = snapshot.visibleNodes
        .where((n) => n.scrollable && n.bounds.width > 40 && n.bounds.height > 40)
        .toList();
    if (scrollables.isEmpty) return viewport;

    NanoNode? best;
    var bestScore = -1.0;
    for (final n in scrollables) {
      final b = n.bounds;
      final cls = n.type.toLowerCase();
      final looksHorizontal = cls.contains('horizontalscrollview') ||
          cls.contains('viewpager') ||
          (b.height < viewport.height * 0.22 && b.width > b.height * 2.0);

      final areaScore = (b.width * b.height) / math.max(1, viewport.width * viewport.height);
      final orientationBonus = isHorizontal
          ? (looksHorizontal ? 1.5 : 0.2)
          : (looksHorizontal ? -1.0 : 1.5);
      final score = areaScore + orientationBonus;
      if (score > bestScore) {
        bestScore = score;
        best = n;
      }
    }
    return best?.bounds ?? viewport;
  }

  /// Estima los límites visibles reales del viewport sin asumir 1080x2400.
  static NanoBounds _estimateViewport(NanoSnapshot snapshot) {
    final candidates = snapshot.visibleNodes.isNotEmpty
        ? snapshot.visibleNodes
        : snapshot.nodes;
    if (candidates.isEmpty) {
      throw StateError('No hay geometría observable para calcular el swipe.');
    }
    var minL = candidates.first.bounds.left;
    var minT = candidates.first.bounds.top;
    var maxR = candidates.first.bounds.right;
    var maxB = candidates.first.bounds.bottom;
    for (final node in candidates.skip(1)) {
      if (node.bounds.left < minL) minL = node.bounds.left;
      if (node.bounds.top < minT) minT = node.bounds.top;
      if (node.bounds.right > maxR) maxR = node.bounds.right;
      if (node.bounds.bottom > maxB) maxB = node.bounds.bottom;
    }
    return NanoBounds(
      left: minL,
      top: minT,
      right: maxR > minL ? maxR : minL + 1,
      bottom: maxB > minT ? maxB : minT + 1,
    );
  }
}
