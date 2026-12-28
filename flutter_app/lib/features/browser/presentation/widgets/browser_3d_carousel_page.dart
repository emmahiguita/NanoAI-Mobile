// QUÉ: Página con transformación tridimensional e indicador de puntos para el carrusel de pestañas.
// CÓMO: Aplica escala y opacidad suave mediante Matrix4 sin oscurecer las vistas con velos negros.
// POR QUÉ: Permite previsualizar pestañas contiguas con sus colores y contenido web real (< 120 líneas).

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class Browser3DCarouselPage extends StatelessWidget {
  const Browser3DCarouselPage({
    super.key,
    required this.controller,
    required this.index,
    required this.currentPage,
    required this.onActivate,
    required this.child,
    this.dismissKey,
    this.onDismiss,
  });

  final PageController controller;
  final int index;
  final int currentPage;
  final VoidCallback onActivate;
  final Widget child;
  final Key? dismissKey;
  final VoidCallback? onDismiss;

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
      } else if (dismissKey != null && onDismiss != null) {
        card = Dismissible(
          key: dismissKey!,
          direction: DismissDirection.up,
          onDismissed: (_) => onDismiss!(),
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

/// Barra inferior del carrusel 3D: `+ Nueva`, indicador de puntos y `Listo` (estilo Safari/M3).
class Browser3DCarouselDots extends StatelessWidget {
  final int count;
  final int currentPage;
  final bool isDark;
  final bool isLandscape;
  final VoidCallback? onAddTab;
  final VoidCallback? onDone;

  const Browser3DCarouselDots({
    super.key,
    required this.count,
    required this.currentPage,
    required this.isDark,
    required this.isLandscape,
    this.onAddTab,
    this.onDone,
  });

  Widget _pill(ColorScheme scheme, {required IconData icon, required String label, required VoidCallback onTap}) =>
      Material(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: scheme.primary),
                const SizedBox(width: 5),
                Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: scheme.onSurface)),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, isLandscape ? 2 : 4, 16, isLandscape ? 4 : 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (onAddTab != null)
            _pill(scheme, icon: CupertinoIcons.add, label: 'Nueva', onTap: onAddTab!)
          else
            const SizedBox(width: 72),
          Flexible(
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
                    final dur = MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 200);
                    return AnimatedContainer(
                      duration: dur,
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
          ),
          if (onDone != null)
            _pill(scheme, icon: CupertinoIcons.checkmark, label: 'Listo', onTap: onDone!)
          else
            const SizedBox(width: 72),
        ],
      ),
    );
  }
}
