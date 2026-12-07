import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/nano_motion.dart';

/// Añade respuesta visual a una acción sin escalar el área táctil del InkWell.
class NanoPressScaleExample extends StatefulWidget {
  const NanoPressScaleExample({
    super.key,
    required this.onPressed,
    required this.child,
  });

  final VoidCallback? onPressed;
  final Widget child;

  @override
  State<NanoPressScaleExample> createState() => _NanoPressScaleExampleState();
}

class _NanoPressScaleExampleState extends State<NanoPressScaleExample> {
  bool _pressed = false;

  /// Conserva la semántica y la confirmación de pulsación del control Material.
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final scales = !reduced && widget.onPressed != null && _pressed;

    return InkWell(
      onTap: widget.onPressed,
      onHighlightChanged: (value) => setState(() => _pressed = value),
      child: AnimatedScale(
        scale: scales ? NanoPressResponse.scaleDown : 1,
        duration: reduced ? Duration.zero : NanoMotionDurations.press,
        curve: NanoMotionCurves.press,
        child: widget.child,
      ),
    );
  }
}
