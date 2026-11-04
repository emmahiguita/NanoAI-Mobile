import 'package:flutter/material.dart';
import '../glass_surface.dart';

/// Apariencia única del búho para FAB y drawer; no posee gestos ni estado global.
class NanoNavigationOwlFace extends StatelessWidget {
  const NanoNavigationOwlFace({
    super.key,
    required this.size,
    required this.brightness,
    this.active = false,
    this.pressed = false,
  });
  final double size;
  final Brightness brightness;
  final bool active, pressed;

  /// Escala el mismo recurso aprobado sin deformarlo ni introducir un borde.
  /// El propietario decide las acciones; GlassSurface conserva el tema compartido.
  @override
  Widget build(BuildContext context) {
    final imageSize = size * .88;
    final scheme = Theme.of(context).colorScheme;
    final dark = brightness == Brightness.dark;
    return GlassSurface(
      width: size,
      height: size,
      radius: size / 2,
      borderWidth: 0,
      padding: EdgeInsets.zero,
      interactive: false,
      autoReflect: false,
      isActive: active,
      opacity: dark ? .68 : .75,
      clarity: .9,
      blur: 18,
      intensity: active || pressed ? .85 : .55,
      depth: 0,
      tint: dark ? const Color(0xFF18314A) : scheme.surface,
      child: Center(
        child: Image.asset(
          'assets/nano/owl_fab_awake.png',
          width: imageSize,
          height: imageSize,
          fit: BoxFit.contain,
          cacheWidth: (imageSize * MediaQuery.devicePixelRatioOf(context))
              .ceil(),
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
        ),
      ),
    );
  }
}
