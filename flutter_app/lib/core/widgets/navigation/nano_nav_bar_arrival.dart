import 'package:flutter/material.dart';
import '../../theme/nano_motion.dart';

/// Ejecuta el efecto animado de transformación al convertir el búho superior
/// en la barra de navegación inferior.
class NanoNavBarArrival extends StatelessWidget {
  const NanoNavBarArrival({super.key, required this.child});
  final Widget child;

  /// Combina expansión desde cápsula central y desplazamiento suave
  /// respetando la preferencia de movimiento reducido sin envolver
  /// `BackdropFilter` en `Opacity` (evita `saveLayer` en GPU).
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0.0, end: 1.0),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : NanoMotionDurations.hero,
    curve: NanoMotionCurves.glassSpring,
    child: child,
    builder: (context, progress, child) {
      final dy = (1.0 - progress) * 24.0;
      final scaleX = 0.72 + (0.28 * progress);
      final scaleY = 0.84 + (0.16 * progress);
      return Transform.translate(
        offset: Offset(0, dy),
        child: Transform.scale(
          scaleX: scaleX,
          scaleY: scaleY,
          alignment: Alignment.bottomCenter,
          child: child,
        ),
      );
    },
  );
}
