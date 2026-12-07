// QUÉ: chip segmentado tipo pill para filtros de familia/categoría en Modelos.
// CÓMO: acepta un [icon] opcional y resalta la selección con el acento del tema activo.
// POR QUÉ: respeta la paleta real del usuario en lugar de fijar un azul único.
import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import 'model_catalog_surface.dart';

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

  /// Mantiene el chip seleccionable con una altura táctil suficiente en ventanas densas.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final activeColor = NanoThemeExtension.of(context).colors.accent;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 160);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? activeColor.withValues(alpha: 0.16)
                : modelCatalogSurface(context).withValues(alpha: 0.60),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? activeColor.withValues(alpha: 0.55)
                  : scheme.outlineVariant.withValues(alpha: 0.50),
              width: 0.85,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 15,
                  color: selected ? activeColor : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? activeColor : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
