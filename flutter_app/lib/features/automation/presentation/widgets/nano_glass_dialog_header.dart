import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';

/// Cabecera compartida: título adaptable y cierre del diálogo que la contiene.
class NanoGlassDialogHeader extends StatelessWidget {
  const NanoGlassDialogHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.onClose,
  });
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final VoidCallback? onClose;

  // Expanded permite títulos largos sin desplazar el botón de cierre.
  @override
  Widget build(BuildContext context) {
    final nanoColors = NanoThemeExtension.of(context).colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedAccent = iconColor ?? nanoColors.accent;
    return Row(
      children: [
        if (icon != null) ...[
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: resolvedAccent.withValues(alpha: 0.15),
              shape: BoxShape.circle,
              border: Border.all(
                color: resolvedAccent.withValues(alpha: 0.30),
                width: 0.8,
              ),
            ),
            child: Icon(
              icon,
              size: 18,
              color: iconColor ?? (isDark ? nanoColors.onSurface : resolvedAccent),
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: nanoColors.onSurface,
                  letterSpacing: -0.25,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: nanoColors.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (onClose != null)
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.close_rounded,
              size: 20,
              color: isDark ? Colors.white54 : const Color(0xFF94A3B8),
            ),
            onPressed: onClose,
          ),
      ],
    );
  }
}
