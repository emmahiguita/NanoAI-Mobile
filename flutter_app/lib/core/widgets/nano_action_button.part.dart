// nano_action_button.part.dart — Botón ejecutivo adaptativo de Nano AI.
// QUÉ HACE: Renderiza [NanoActionButton] con estética frosted glass en modo primario u outlined.
// CÓMO FUNCIONA: Determina el brillo real mediante [NanoPaletteBrightness.isDark] sobre [NanoColors].
// POR QUÉ EXISTE: Separa el botón de `nano_components.dart` para cumplir < 200 líneas y SRP.

part of 'nano_components.dart';

/// Botón de acción estandarizado con estética de cristal líquido / frosted glass.
class NanoActionButton extends StatelessWidget {
  const NanoActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = true,
    this.expanded = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool primary;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final isDark = NanoPaletteBrightness.isDark(colors);

    final Widget button;
    if (primary) {
      button = Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: isDark
              ? colors.primary.withValues(alpha: 0.16)
              : colors.primary.withValues(alpha: 0.12),
          border: Border.all(
            color: isDark
                ? colors.primary.withValues(alpha: 0.38)
                : colors.primary.withValues(alpha: 0.32),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: colors.primary.withValues(alpha: isDark ? 0.12 : 0.06),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: NanoIcons.small, color: colors.onSurface),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: colors.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else {
      button = OutlinedButton.icon(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.onSurface.withValues(alpha: 0.8),
          side: BorderSide(
            color: colors.outlineVariant.withValues(alpha: 0.4),
            width: 1.0,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        ),
        icon: icon != null ? Icon(icon, size: NanoIcons.small) : null,
        label: Text(
          label,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: -0.2,
            color: colors.onSurface.withValues(alpha: 0.8),
          ),
        ),
      );
    }

    return expanded ? SizedBox(width: double.infinity, child: button) : button;
  }
}
