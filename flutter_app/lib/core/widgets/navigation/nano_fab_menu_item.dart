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

  /// Fila limpia sin bordes ni cajas alrededor del icono, con respuesta táctil suave.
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
          constraints: const BoxConstraints(minHeight: 46),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  widget.label,
                  textAlign: TextAlign.right,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                    shadows: [
                      Shadow(
                        color: Colors.black.withValues(alpha: 0.68),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox.square(
                dimension: 28,
                child: Center(
                  child: Icon(
                    widget.icon,
                    size: 21,
                    color: Colors.white,
                    shadows: [
                      Shadow(
                        color: Colors.black.withValues(alpha: 0.68),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
