// messaging_glass_icon_button.dart
// QUÉ HACE: Botón táctil con efecto de vidrio esmerilado translúcido iOS y área táctil accesible.
// CÓMO FUNCIONA: Visual 34dp centrado en área táctil 44x44 dp, con soporte para badge de conexión.
// POR QUÉ: Cumple pautas de accesibilidad (área táctil >= 44dp) y diseño iOS Liquid Glass (< 95 líneas).
library;

import 'package:flutter/material.dart';

class IosGlassIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final String? tooltip;
  final double size, iconSize;
  final Color? iconColor;
  final bool hasBadge;
  final Color? badgeColor;

  const IosGlassIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.onLongPress,
    this.tooltip,
    this.size = 34,
    this.iconSize = 17,
    this.iconColor,
    this.hasBadge = false,
    this.badgeColor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultIconColor = scheme.onSurfaceVariant;

    final button = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(size / 2),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh.withValues(
                    alpha: isDark ? 0.55 : 0.72,
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(
                      alpha: isDark ? 0.45 : 0.65,
                    ),
                    width: 0.75,
                  ),
                ),
                child: Center(
                  child: Icon(
                    icon,
                    size: iconSize,
                    color: iconColor ?? defaultIconColor,
                  ),
                ),
              ),
              if (hasBadge)
                Positioned(
                  top: 5,
                  right: 5,
                  child: Container(
                    width: 7.5,
                    height: 7.5,
                    decoration: BoxDecoration(
                      color: badgeColor ?? scheme.primary,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: scheme.surface,
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    return tooltip != null
        ? Semantics(label: tooltip, button: true, child: button)
        : button;
  }
}
