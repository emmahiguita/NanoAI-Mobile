// nano_personal_liquid_controls.dart — Botón y chips Liquid Glass para Nano Personal.
// QUÉ HACE: Implementa NanoGlassButton y NanoGlassChip reutilizando NanoPersonalLiquidPalette.
// POR QUÉ: Mantiene la lógica interactiva y animaciones táctiles por debajo de 199 líneas.
library;

import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/theme/nano_motion.dart';
import '../../../../core/widgets/nano_liquid_button_surface.dart';
import 'nano_personal_liquid_theme.dart';

/// Botón violeta tipo vidrio líquido con escala táctil al presionar.
class NanoGlassButton extends StatefulWidget {
  const NanoGlassButton({
    super.key,
    required this.onPressed,
    required this.icon,
    required this.label,
  });

  final VoidCallback? onPressed;
  final IconData icon;
  final String label;

  @override
  State<NanoGlassButton> createState() => _NanoGlassButtonState();
}

class _NanoGlassButtonState extends State<NanoGlassButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final isDark = NanoPaletteBrightness.isDark(colors);
    final fg = NanoPaletteBrightness.buttonForeground(colors.primary, isDark);
    final enabled = widget.onPressed != null;
    final reduceMotion = NanoMotion.reduceMotion(context);
    final radius = BorderRadius.circular(16);
    return AnimatedScale(
      scale: _pressed && enabled ? NanoPressResponse.scaleDown : 1.0,
      duration: reduceMotion ? Duration.zero : NanoMotionDurations.press,
      curve: NanoMotionCurves.press,
      child: NanoLiquidButtonSurface(
        colors: colors,
        isDark: isDark,
        radius: 16,
        disabled: !enabled,
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: widget.onPressed,
            onHighlightChanged: (v) => setState(() => _pressed = v),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.icon, size: 17, color: fg),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      widget.label,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: fg,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.1,
                      ),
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

/// Chip cristalino compacto para filtros de categoría con contadores dinámicos.
class NanoGlassChip extends StatelessWidget {
  const NanoGlassChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = NanoPersonalLiquidPalette.of(context);
    final reduceMotion = NanoMotion.reduceMotion(context);
    final radius = BorderRadius.circular(14);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : NanoMotionDurations.standard,
          curve: NanoMotionCurves.emphasized,
          constraints: const BoxConstraints(minHeight: 34),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: radius,
            color: selected ? p.translucentLavender : p.lavenderWhite,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                Icon(Icons.check_rounded, size: 14, color: p.primaryText),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: p.primaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
