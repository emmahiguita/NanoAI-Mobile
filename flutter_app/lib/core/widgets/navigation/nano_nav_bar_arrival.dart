import 'package:flutter/material.dart';
import '../../theme/nano_motion.dart';

/// Ejecuta el efecto animado de transformación al convertir el búho superior
/// en la barra de navegación inferior.
class NanoNavBarArrival extends StatelessWidget {
  const NanoNavBarArrival({super.key, required this.child});
  final Widget child;

  /// Combina expansión desde cápsula central, desplazamiento suave y opacidad
  /// respetando la preferencia de movimiento reducido del sistema.
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0.0, end: 1.0),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : NanoMotionDurations.hero,
    curve: NanoMotionCurves.glassSpring,
    child: child,
    builder: (context, progress, child) {
      final opacity = progress.clamp(0.0, 1.0);
      final dy = (1.0 - progress) * 24.0;
      final scaleX = 0.72 + (0.28 * progress);
      final scaleY = 0.84 + (0.16 * progress);
      return Opacity(
        opacity: opacity,
        child: Transform.translate(
          offset: Offset(0, dy),
          child: Transform.scale(
            scaleX: scaleX,
            scaleY: scaleY,
            alignment: Alignment.bottomCenter,
            child: child,
          ),
        ),
      );
    },
  );
}
