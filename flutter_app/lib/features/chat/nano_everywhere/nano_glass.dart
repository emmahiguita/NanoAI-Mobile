import 'package:flutter/material.dart';
import '../../../core/widgets/glass_surface.dart';

/// Adaptador del panel de Búho AI al cristal universal de Nano sin shimmer animado.
/// Conserva color, opacidad y blur del tema compartido con 0 % costo de GPU en reposo.
class NanoGlass extends StatelessWidget {
  const NanoGlass({
    super.key,
    required this.child,
    this.radius = 24,
    this.blur = 32,
  });

  final Widget child;
  final double radius, blur;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: GlassSurface(
      radius: radius,
      blur: blur,
      interactive: false,
      padding: EdgeInsets.zero,
      child: child,
    ),
  );
}
