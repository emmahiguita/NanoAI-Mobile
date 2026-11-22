import 'package:flutter/material.dart';
import '../../theme/nano_motion.dart';

/// Fila flotante con texto a la izquierda, icono monocromo al extremo y respuesta táctil.
class NanoFabMenuItem extends StatefulWidget {
  const NanoFabMenuItem({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  State<NanoFabMenuItem> createState() => _NanoFabMenuItemState();
}

class _NanoFabMenuItemState extends State<NanoFabMenuItem> {
  bool _pressed = false;

  /// El fondo oscuro pertenece solo al icono; la fila completa recibe el toque
  /// con compresión sutil siguiendo [NanoPressResponse].
  @override
  Widget build(BuildContext context) {
    final reduced = NanoMotion.reduceMotion(context);
    return AnimatedScale(
      scale: reduced ? 1.0 : (_pressed ? NanoPressResponse.scaleDown : 1.0),
      alignment: Alignment.centerRight,
      duration: NanoMotion.adapt(context, NanoMotionDurations.press),
      curve: NanoMotionCurves.press,
      child: InkWell(
        onTap: widget.onTap,
        onHighlightChanged: (active) {
          if (_pressed != active) setState(() => _pressed = active);
        },
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  widget.label,
                  textAlign: TextAlign.right,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: SizedBox.square(
                  dimension: 32,
                  child: Icon(widget.icon, size: 20, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
