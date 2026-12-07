import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/nano_motion.dart';

/// Superpone un indicador decorativo que deja intactas las pestañas y el editor.
class NanoTabIndicatorExample extends StatelessWidget {
  const NanoTabIndicatorExample({
    super.key,
    required this.index,
    required this.count,
    required this.color,
  }) : assert(count > 0),
       assert(index >= 0 && index < count);

  final int index;
  final int count;
  final Color color;

  /// Coloca la píldora en una fila de destinos de igual ancho y respeta RTL.
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final start = count == 1 ? 0.0 : -1.0 + 2.0 * index / (count - 1);

    return IgnorePointer(
      child: AnimatedAlign(
        alignment: AlignmentDirectional(start, 0),
        duration: reduced ? Duration.zero : NanoMotionDurations.standard,
        curve: NanoMotionCurves.emphasized,
        child: FractionallySizedBox(
          widthFactor: 1 / count,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: color,
              shape: const StadiumBorder(),
            ),
          ),
        ),
      ),
    );
  }
}
