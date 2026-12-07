import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/nano_motion.dart';

/// Desvanece un icono pasivo identificado por el estado real de la interfaz.
class NanoStateFadeExample extends StatelessWidget {
  const NanoStateFadeExample({
    super.key,
    required this.stateId,
    required this.icon,
  });

  final Object stateId;
  final IconData icon;

  /// Excluye el icono saliente de las tecnologías de asistencia durante el solapamiento.
  @override
  Widget build(BuildContext context) {
    final child = Icon(icon, key: ValueKey(stateId));
    if (MediaQuery.disableAnimationsOf(context)) return child;

    return AnimatedSwitcher(
      duration: NanoMotionDurations.quick,
      switchInCurve: NanoMotionCurves.standardDecel,
      switchOutCurve: NanoMotionCurves.standardAccel,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.center,
        children: [
          for (final outgoing in previous) ExcludeSemantics(child: outgoing),
          if (current != null) current,
        ],
      ),
      child: child,
    );
  }
}
