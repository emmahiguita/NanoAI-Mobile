// model_action_components.dart — Componentes atómicos de estilo iOS para el catálogo de modelos.
// QUÉ HACE: Provee el botón háptico de acción y reexporta píldoras de segmentación y encabezados.
// CÓMO FUNCIONA: Widget sin estado desacoplado con NanoThemeExtension y micro-interacciones.
// POR QUÉ: Estandariza la estética en tarjetas de modelos sin código muerto (< 200 líneas).
import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
export 'model_filter_pill.dart';
export 'model_section_header.dart';

class IosActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final Color? color;
  final bool filled;

  const IosActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.color,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final effectiveColor = color ?? colors.primary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(NanoRadius.small),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: filled
                ? effectiveColor
                : effectiveColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(NanoRadius.small),
            border: filled
                ? null
                : Border.all(
                    color: effectiveColor.withValues(alpha: 0.25),
                    width: 0.8,
                  ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 13,
                color: filled ? colors.surface : effectiveColor,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: filled ? colors.surface : effectiveColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
