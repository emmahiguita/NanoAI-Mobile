// nano_glass.dart — Cápsula de vidrio óptico para el panel flotante.
// QUÉ: Contenedor glassmorphism con blur, gradiente y borde luminoso.
// CÓMO: Delega en GlassSurface unificado con reflejos iOS y tinte adaptativo.
// POR QUÉ: Sin paquetes externos; funciona sobre contenido Flutter (no sistema).
import 'package:flutter/material.dart';
import 'package:nanoai/core/widgets/glass_surface.dart';

/// Vidrio óptico sin paquetes adicionales; delega en [GlassSurface] universal.
class NanoGlass extends StatelessWidget {
  const NanoGlass({super.key, required this.child, this.radius = 30});
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return RepaintBoundary(
      child: GlassSurface(
        radius: radius,
        blur: 22,
        opacity: .64,
        clarity: .88,
        intensity: .75,
        depth: 1.4,
        interactive: false,
        padding: EdgeInsets.zero,
        tint: dark ? const Color(0xFF10233F) : Colors.white,
        child: child,
      ),
    );
  }
}
