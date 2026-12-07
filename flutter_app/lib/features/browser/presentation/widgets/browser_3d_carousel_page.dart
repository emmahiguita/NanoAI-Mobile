// QUÉ: Página con transformación tridimensional e indicador de puntos para el carrusel de pestañas.
// CÓMO: Aplica escala y opacidad suave mediante Matrix4 sin oscurecer las vistas con velos negros.
// POR QUÉ: Permite previsualizar pestañas contiguas con sus colores y contenido web real (< 120 líneas).

import 'package:flutter/material.dart';

class Browser3DCarouselPage extends StatelessWidget {
  const Browser3DCarouselPage({
    super.key,
    required this.controller,
    required this.index,
    required this.currentPage,
    required this.onActivate,
    required this.child,
  });

  final PageController controller;
  final int index;
  final int currentPage;
  final VoidCallback onActivate;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    child: child,
    builder: (context, pageChild) {
      final hasMetrics =
          controller.hasClients && controller.position.haveDimensions;
      final distance =
          ((hasMetrics ? controller.page : null) ?? currentPage.toDouble()) -
          index;
      final scale = (1.0 - (distance.abs() * 0.10)).clamp(0.88, 1.0);
      final translateY = (distance.abs() * 12.0).clamp(0.0, 20.0);
      final rotateY = (distance * 0.08).clamp(-0.14, 0.14);
      final isCurrent = index == currentPage;

      // Evita Opacity() durante el scroll para no forzar saveLayer() en cada cuadro.
      Widget card = IgnorePointer(
        ignoring: !isCurrent,
        child: RepaintBoundary(child: pageChild),
      );

      if (!isCurrent) {
        card = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onActivate,
          child: card,
        );
      }

      return Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.001)
          ..translateByDouble(0.0, translateY, 0.0, 1.0)
          ..rotateY(rotateY)
          ..scaleByDouble(scale, scale, 1.0, 1.0),
        child: card,
      );
    },
  );
}

/// Indicador inferior de pestañas en cápsula esmerilada para el carrusel 3D.
class Browser3DCarouselDots extends StatelessWidget {
  final int count;
  final int currentPage;
  final bool isDark;
  final bool isLandscape;

  const Browser3DCarouselDots({
    super.key,
    required this.count,
    required this.currentPage,
    required this.isDark,
    required this.isLandscape,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(
        top: isLandscape ? 2 : 4,
        bottom: isLandscape ? 4 : 10,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(16),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(count, (idx) {
              final isSel = idx == currentPage;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                width: isSel ? 18 : 6,
                height: 4,
                decoration: BoxDecoration(
                  color: isSel ? scheme.primary : scheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
