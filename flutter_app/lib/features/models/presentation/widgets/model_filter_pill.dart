// model_filter_pill.dart — Chip segmentado con profundidad 3D de relleno para Modelos.
// QUÉ HACE: Renderiza los filtros de familia/categoría (Todos, Qwen, Gemma, Granite, etc.).
// CÓMO FUNCIONA: Envuelve la cápsula en [NanoLiquidButtonSurface] (`filled: selected`)
//   para otorgar profundidad 3D táctil sin bordes de color, idéntica a Mensajería.
// POR QUÉ: Unifica la estética 3D universal en todos los chips de la app (< 100 líneas).
library;

import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/nano_liquid_button_surface.dart';

class IosSegmentPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const IosSegmentPill({
    super.key,
    required this.label,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = selected
        ? NanoPaletteBrightness.buttonForeground(colors.primary, isDark)
        : colors.onSurfaceVariant;

    return Semantics(
      selected: selected,
      button: true,
      child: NanoLiquidButtonSurface(
        colors: colors,
        isDark: isDark,
        radius: 999,
        filled: selected,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(999),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 14, color: fg),
                    const SizedBox(width: 5),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
